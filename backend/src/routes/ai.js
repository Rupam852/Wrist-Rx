const express = require('express');
const router = express.Router();
const https = require('https');
const { authMiddleware } = require('../middleware/auth');
const AiConversation = require('../models/AiConversation');
const HealthData = require('../models/HealthData');
const User = require('../models/User');

// Verified live OpenRouter free fallback chain
const OPENROUTER_FALLBACK_CHAIN = [
  'openrouter/free',
  'nvidia/nemotron-3.5-lightning:free',
  'liquid/lfm-3-1.7b:free',
  'prime-intellect/intellect-4:free',
];

function callOpenRouterSingle(apiKey, model, messages) {
  const body = JSON.stringify({
    model: model || 'openrouter/free',
    messages,
    temperature: 0.7,
    max_tokens: 1024,
  });

  return new Promise((resolve) => {
    const options = {
      hostname: 'openrouter.ai',
      path: '/api/v1/chat/completions',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Bearer ${apiKey}`,
        'HTTP-Referer': 'https://wrist-rx.vercel.app',
        'X-Title': 'Wrist Rx',
        'Content-Length': Buffer.byteLength(body),
      },
    };

    const req = https.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => (data += chunk));
      res.on('end', () => {
        try {
          const parsed = JSON.parse(data);
          if (parsed.error) {
            const code = parsed.error.code || res.statusCode;
            const msg = parsed.error.message || 'Unknown OpenRouter Error';
            if (code === 401 || code === 403 || msg.toLowerCase().includes('api key') || msg.toLowerCase().includes('unauthorized')) {
              return resolve(`⚠️ API Key Error (${code}): Invalid OpenRouter API key. Please check your key at openrouter.ai/keys and save it in Settings.`);
            }
            if (code === 402) {
              return resolve(`⚠️ Credits Error (402): Insufficient OpenRouter credits for '${model}'. Select a ':free' model in Settings.`);
            }
            if (code === 404 || msg.toLowerCase().includes('not found')) {
              return resolve(`⚠️ Model Error (${code}): Model '${model}' not found on OpenRouter.`);
            }
            if (code === 429 || msg.toLowerCase().includes('rate') || msg.toLowerCase().includes('quota')) {
              return resolve(`⚠️ Quota Limit (${code}): Rate limit reached for '${model}'.`);
            }
            return resolve(`⚠️ OpenRouter Error (${code}): ${msg}`);
          }

          const content = parsed?.choices?.[0]?.message?.content;
          if (typeof content === 'string' && content.trim().length > 0) {
            return resolve(content.trim());
          }
          resolve('⚠️ No response generated. Please check your OpenRouter API key and selected model.');
        } catch (e) {
          resolve(`⚠️ Response Error: Failed to parse OpenRouter response (${e.message})`);
        }
      });
    });

    req.on('error', (err) => {
      resolve(`⚠️ Network Error: Unable to reach OpenRouter (${err.message})`);
    });
    req.setTimeout(35000, () => {
      req.destroy(new Error('Request timed out'));
    });
    req.write(body);
    req.end();
  });
}

function isErrorResponse(resp) {
  return typeof resp === 'string' && resp.startsWith('⚠️');
}

async function callOpenRouter(apiKey, requestedModel, messages) {
  const normalized =
    !requestedModel ||
    requestedModel === 'auto' ||
    requestedModel.startsWith('gemini')
      ? 'openrouter/free'
      : requestedModel;

  const firstResp = await callOpenRouterSingle(apiKey, normalized, messages);
  if (!isErrorResponse(firstResp)) return firstResp;

  if (firstResp.includes('API Key Error')) return firstResp;

  // Fallback across verified free OpenRouter models on rate-limit / unavailability
  for (const fb of OPENROUTER_FALLBACK_CHAIN) {
    if (fb === normalized) continue;
    const fbResp = await callOpenRouterSingle(apiKey, fb, messages);
    if (!isErrorResponse(fbResp)) return fbResp;
    if (fbResp.includes('API Key Error')) return fbResp;
  }

  return firstResp;
}

// POST /api/ai/chat — Send message & get OpenRouter AI response
router.post('/chat', authMiddleware, async (req, res) => {
  try {
    const uid = req.user.uid;
    const { message, apiKey, model, healthData } = req.body;

    if (!message) return res.status(400).json({ success: false, message: 'Message is required' });
    if (!apiKey) return res.status(400).json({ success: false, message: 'OpenRouter API key is required' });

    const user = await User.findById(uid).select('profile settings');
    const todayStr = new Date().toISOString().split('T')[0];
    const healthDoc = await HealthData.findOne({ userId: uid, date: todayStr }).select('dailySummary');

    const hr = healthData?.heartRate ?? healthDoc?.dailySummary?.avgHeartRate ?? 0;
    const sys = healthData?.systolic ?? healthDoc?.dailySummary?.avgSystolic ?? 0;
    const dia = healthData?.diastolic ?? healthDoc?.dailySummary?.avgDiastolic ?? 0;
    const steps = healthData?.steps ?? healthDoc?.dailySummary?.totalSteps ?? 0;
    const spo2 = healthData?.spo2 ?? 0;

    const systemContext = `You are a personal health AI assistant for the Wrist Rx app.
User profile:
- Age: ${user?.profile?.age || 'Unknown'}
- Gender: ${user?.profile?.gender || 'Unknown'}
- Medical conditions: ${user?.profile?.conditions?.join(', ') || 'None'}
- Health goals: ${user?.profile?.goals?.join(', ') || 'Not set'}
- Activity level: ${user?.profile?.activityLevel || 'Unknown'}

Today's current health data:
- Heart Rate: ${hr > 0 ? hr + ' BPM' : 'Not recorded'}
- Blood Pressure: ${sys > 0 && dia > 0 ? `${sys}/${dia} mmHg` : 'Not recorded'}
- Blood Oxygen (SpO2): ${spo2 > 0 ? spo2 + '%' : 'Not recorded'}
- Steps Count: ${steps > 0 ? steps : '0'}

Give concise, personalized health advice based on the user's data. Always recommend consulting a doctor for medical concerns. Keep formatting clean and mobile-friendly — avoid horizontal rules (*** or ---) and excessive # headings. For any prices, supplements, tests, or diet costs, always use Indian Rupees (INR / ₹) instead of USD ($). When sharing a daily routine or plan, use clear numbered steps or a concise 2-3 column table.`;

    let conv = await AiConversation.findOne({ userId: uid });
    if (!conv) conv = await AiConversation.create({ userId: uid, messages: [] });

    const apiMessages = [
      { role: 'system', content: systemContext },
      { role: 'user', content: message },
    ];

    const aiResponse = await callOpenRouter(apiKey, model || user?.settings?.aiModel, apiMessages);

    conv.messages.push({ role: 'user', content: message });
    conv.messages.push({ role: 'ai', content: aiResponse });

    if (conv.messages.length > 50) conv.messages = conv.messages.slice(-50);
    await conv.save();

    res.json({ success: true, response: aiResponse });
  } catch (error) {
    console.error('AI chat error:', error);
    res.status(500).json({ success: false, message: error.message });
  }
});

// GET /api/ai/conversation/:uid — Get conversation history
router.get('/conversation/:uid', authMiddleware, async (req, res) => {
  try {
    if (req.params.uid !== req.user.uid) return res.status(403).json({ success: false, message: 'Forbidden' });

    const conv = await AiConversation.findOne({ userId: req.params.uid });
    res.json({ success: true, messages: conv?.messages || [], onboardingComplete: conv?.onboardingComplete || false });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// DELETE /api/ai/conversation/:uid — Clear user AI chat history from cloud database
router.delete('/conversation/:uid', authMiddleware, async (req, res) => {
  try {
    if (req.params.uid !== req.user.uid) return res.status(403).json({ success: false, message: 'Forbidden' });

    await AiConversation.deleteMany({ userId: req.user.uid });
    res.json({ success: true, message: 'AI conversation history deleted from cloud' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// POST /api/ai/onboarding/complete — Mark onboarding done
router.post('/onboarding/complete', authMiddleware, async (req, res) => {
  try {
    const uid = req.user.uid;
    await AiConversation.findOneAndUpdate(
      { userId: uid },
      { $set: { onboardingComplete: true } },
      { upsert: true, new: true }
    );
    res.json({ success: true, message: 'Onboarding marked complete' });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// POST /api/ai/watch-autoconfig — Analyze raw BLE logs & return dynamic JSON decoding rules
router.post('/watch-autoconfig', authMiddleware, async (req, res) => {
  try {
    const { apiKey, model, watchName, manufacturer, logs } = req.body;
    if (!apiKey) return res.status(400).json({ success: false, message: 'OpenRouter API key is required' });
    if (!logs || !Array.isArray(logs) || logs.length === 0) {
      return res.status(400).json({ success: false, message: 'Watch BLE logs are required' });
    }

    const prompt = `You are an embedded BLE smartwatch protocol engineer.
Analyze these raw BLE logs for watch "${watchName || 'Unknown'}" (Manufacturer: "${manufacturer || 'Unknown'}") and return ONLY valid JSON (no markdown, no code fences) with this exact schema:
{
  "rules": [
    {
      "uuidContains": "lowercase hex uuid substring like fee3 or fff1",
      "headerHex": "optional space-separated hex prefix like FE EA or empty string",
      "metric": "hr | spo2 | steps | battery",
      "cmdIndex": -1,
      "cmdValueHex": "",
      "valueIndex": 0,
      "byteCount": 1
    }
  ],
  "txProbesHex": ["optional hex strings like AB 51"],
  "summary": "one-line summary"
}

Logs:
${logs.slice(-60).join('\n')}`;

    const raw = await callOpenRouter(apiKey, model, [
      { role: 'user', content: prompt },
    ]);

    if (isErrorResponse(raw)) {
      return res.status(502).json({ success: false, message: raw });
    }

    const jsonMatch = raw.match(/\{[\s\S]*\}/);
    if (!jsonMatch) {
      return res.status(422).json({ success: false, message: 'AI did not return valid JSON rules' });
    }

    const config = JSON.parse(jsonMatch[0]);
    const validRules = Array.isArray(config.rules)
      ? config.rules.filter((r) => {
          if (!r || typeof r !== 'object') return false;
          const hasUuid = typeof r.uuidContains === 'string' && r.uuidContains.trim().length > 0;
          const hasHeader = typeof r.headerHex === 'string' && r.headerHex.trim().length > 0;
          const hasCmd = Number.isInteger(r.cmdIndex) && r.cmdIndex >= 0 && typeof r.cmdValueHex === 'string' && r.cmdValueHex.trim().length > 0;
          return hasUuid || hasHeader || hasCmd;
        })
      : [];

    if (validRules.length === 0) {
      return res.status(422).json({ success: false, message: 'AI returned no rules with a valid packet discriminator' });
    }

    config.rules = validRules;
    res.json({ success: true, config });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

module.exports = router;
