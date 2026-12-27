/* ════════════════════════════════════════════════════════════════
   Wrist Rx Landing Page JavaScript - Interactive Modals & Scroll
   Developed by Rupam Bairagya
   ════════════════════════════════════════════════════════════════ */

// ── Theme Toggle (Dark / Eye-Comfort Light Mode) ──────────────────────
(function initThemeToggle() {
  const root = document.documentElement;
  const toggleBtn = document.getElementById('theme-toggle');

  function applyTheme(theme) {
    const label = toggleBtn ? toggleBtn.querySelector('.theme-label') : null;
    if (theme === 'light') {
      root.setAttribute('data-theme', 'light');
      if (toggleBtn) {
        toggleBtn.setAttribute('aria-label', 'Switch to Dark Mode');
        toggleBtn.setAttribute('title', 'Switch to Dark Mode');
        toggleBtn.setAttribute('aria-pressed', 'true');
        if (label) label.textContent = 'Dark';
      }
    } else {
      root.removeAttribute('data-theme');
      if (toggleBtn) {
        toggleBtn.setAttribute('aria-label', 'Switch to Light Mode');
        toggleBtn.setAttribute('title', 'Switch to Light Mode');
        toggleBtn.setAttribute('aria-pressed', 'false');
        if (label) label.textContent = 'Light';
      }
    }
  }

  let savedTheme = 'light';
  try {
    savedTheme = localStorage.getItem('wristrx_theme') || 'light';
  } catch (_) { }
  applyTheme(savedTheme);

  if (toggleBtn) {
    toggleBtn.addEventListener('click', () => {
      const next = root.getAttribute('data-theme') === 'light' ? 'dark' : 'light';
      applyTheme(next);
      try {
        localStorage.setItem('wristrx_theme', next);
      } catch (_) { }
    });
  }
})();

// Smooth Scroll to Section without updating URL address bar
function scrollToSection(sectionId) {
  if (!sectionId) {
    window.scrollTo({ top: 0, behavior: 'smooth' });
  } else {
    const element = document.getElementById(sectionId);
    if (element) {
      element.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }
  if (window.location.hash && history.replaceState) {
    history.replaceState(null, '', window.location.pathname + window.location.search);
  }
}

document.addEventListener('click', (e) => {
  const link = e.target.closest('a[href^="#"]');
  if (!link) return;
  const href = link.getAttribute('href');
  if (!href || !href.startsWith('#')) return;
  e.preventDefault();
  scrollToSection(href.slice(1));
});

if (window.location.hash && history.replaceState) {
  history.replaceState(null, '', window.location.pathname + window.location.search);
}

// ── Hamburger Mobile Menu ─────────────────────────────────────────
function toggleMobileMenu() {
  const menu = document.getElementById('mobile-menu');
  const btn = document.getElementById('hamburger-btn');
  const backdrop = document.getElementById('mobile-backdrop');
  if (!menu) return;

  const isOpen = menu.classList.contains('open');
  if (isOpen) {
    closeMobileMenu();
  } else {
    menu.classList.add('open');
    btn && btn.classList.add('open');
    btn && btn.setAttribute('aria-expanded', 'true');
    backdrop && backdrop.classList.add('open');
  }
}

function closeMobileMenu() {
  const menu = document.getElementById('mobile-menu');
  const btn = document.getElementById('hamburger-btn');
  const backdrop = document.getElementById('mobile-backdrop');
  if (!menu) return;
  menu.classList.remove('open');
  btn && btn.classList.remove('open');
  btn && btn.setAttribute('aria-expanded', 'false');
  backdrop && backdrop.classList.remove('open');
}

document.addEventListener('DOMContentLoaded', () => {
  const hamburgerBtn = document.getElementById('hamburger-btn');
  if (hamburgerBtn) {
    hamburgerBtn.addEventListener('click', toggleMobileMenu);
  }
});

// Sticky Navbar Scroll Effect
window.addEventListener('scroll', () => {
  const navbar = document.getElementById('navbar');
  if (window.scrollY > 40) {
    navbar.classList.add('scrolled');
  } else {
    navbar.classList.remove('scrolled');
  }
});

// Modal Functions
function openModal(modalId) {
  const modal = document.getElementById(modalId);
  if (modal) {
    modal.classList.add('active');
    document.body.style.overflow = 'hidden';
  }
}

function closeModal(modalId) {
  const modal = document.getElementById(modalId);
  if (modal) {
    modal.classList.remove('active');
    document.body.style.overflow = 'auto';
  }
}

// Photo Preview Modal Function
function previewImage(src, name, role = 'Collaborator') {
  const modalSrc = document.getElementById('img-modal-src');
  const modalTitle = document.getElementById('img-modal-title');
  const modalSubtitle = document.getElementById('img-modal-subtitle');

  if (modalSrc && modalTitle) {
    modalSrc.src = src;
    modalTitle.textContent = name;
    if (modalSubtitle) {
      modalSubtitle.textContent = role;
    }
    openModal('img-modal-overlay');
  }
}

// Close Modal on Escape Keypress
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') {
    closeMobileMenu();
    closeModal('img-modal-overlay');
    closeModal('download-modal');
    closeModal('developer-email-modal');
  }
});

// Intersection Observer for Smooth Scroll Reveal (staggered cascade on scroll)
document.addEventListener('DOMContentLoaded', () => {
  const revealElements = document.querySelectorAll('.reveal');

  if (!('IntersectionObserver' in window)) {
    revealElements.forEach(el => el.classList.add('active'));
    return;
  }

  const revealObserver = new IntersectionObserver((entries) => {
    entries.forEach(entry => {
      if (entry.isIntersecting) {
        entry.target.classList.add('active');
      } else if (entry.boundingClientRect.top > window.innerHeight * 0.9) {
        entry.target.classList.remove('active');
      }
    });
  }, {
    root: null,
    threshold: 0.08,
    rootMargin: '0px 0px -50px 0px'
  });

  revealElements.forEach(el => revealObserver.observe(el));
});

// ── Copy Download Link ────────────────────────────────────────────────
function copyDownloadLink() {
  const url = 'https://neo-files-transfer.pages.dev/download/ad3a54a49ab4';
  const btn = document.getElementById('copy-btn');

  navigator.clipboard.writeText(url).then(() => {
    // Show copied state
    btn.classList.add('copied');
    btn.innerHTML = `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>`;

    // Reset after 2 seconds
    setTimeout(() => {
      btn.classList.remove('copied');
      btn.innerHTML = `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2" ry="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>`;
    }, 2000);
  }).catch(() => {
    // Fallback for older browsers
    const el = document.createElement('textarea');
    el.value = url;
    document.body.appendChild(el);
    el.select();
    document.execCommand('copy');
    document.body.removeChild(el);
  });
}

// ── Copy Developer Email ──────────────────────────────────────────────
function copyDeveloperEmail() {
  const email = 'rupambairagya08@gmail.com';
  const btn = document.getElementById('copy-email-btn');

  navigator.clipboard.writeText(email).then(() => {
    if (!btn) return;
    btn.classList.add('copied');
    btn.innerHTML = `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>`;

    setTimeout(() => {
      btn.classList.remove('copied');
      btn.innerHTML = `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2" ry="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>`;
    }, 2000);
  }).catch(() => {
    const el = document.createElement('textarea');
    el.value = email;
    document.body.appendChild(el);
    el.select();
    document.execCommand('copy');
    document.body.removeChild(el);
  });
}
