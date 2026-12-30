(function (global) {
  'use strict';

  var DEFAULT_API_BASE = 'https://api.wekloop.com/v1';
  var DEFAULT_FALLBACK_URL = 'https://wekloop.com';
  var FETCH_TIMEOUT_MS = 8000;
  var SAFE_TEL_RE = /^\+?[0-9\-\s()]{5,20}$/;

  var state = {
    apiKey: null,
    apiBaseUrl: DEFAULT_API_BASE,
    country: null,
    initialized: false,
  };

  function isLocalhostHost(hostname) {
    var h = String(hostname || '').toLowerCase();
    return h === 'localhost' || h === '127.0.0.1' || h === '[::1]';
  }

  function validateApiBaseUrl(raw) {
    var candidate = String(raw || DEFAULT_API_BASE).trim();
    var parsed;
    try {
      parsed = new URL(candidate);
    } catch (_err) {
      throw new Error('WekLoopAds.init requires a valid HTTPS apiBaseUrl');
    }
    if (parsed.username || parsed.password) {
      throw new Error('WekLoopAds apiBaseUrl must not contain credentials');
    }
    if (parsed.protocol !== 'https:' && !(parsed.protocol === 'http:' && isLocalhostHost(parsed.hostname))) {
      throw new Error('WekLoopAds apiBaseUrl must use https://');
    }
    return parsed.toString().replace(/\/+$/, '');
  }

  function sanitizeHttpsUrl(raw) {
    if (!raw || typeof raw !== 'string') return null;
    try {
      var parsed = new URL(raw.trim());
      if (parsed.protocol !== 'https:') return null;
      if (!parsed.hostname || parsed.username || parsed.password) return null;
      return parsed.toString();
    } catch (_err) {
      return null;
    }
  }

  function sanitizeCtaUrl(raw) {
    if (!raw || typeof raw !== 'string') return DEFAULT_FALLBACK_URL;
    var trimmed = raw.trim();
    if (trimmed.toLowerCase().indexOf('tel:') === 0) {
      var numberPart = trimmed.slice(4);
      if (SAFE_TEL_RE.test(numberPart) && !/[*#%]/.test(numberPart)) {
        return 'tel:' + numberPart.replace(/\s+/g, '');
      }
      return DEFAULT_FALLBACK_URL;
    }
    return sanitizeHttpsUrl(trimmed) || DEFAULT_FALLBACK_URL;
  }

  function postJson(path, body, externalSignal) {
    if (!state.apiKey) {
      return Promise.reject(new Error('WekLoopAds.init({ apiKey }) must be called first.'));
    }

    var controller = typeof AbortController === 'function' ? new AbortController() : null;
    var timeoutId = null;
    if (controller) {
      timeoutId = setTimeout(function () {
        controller.abort();
      }, FETCH_TIMEOUT_MS);
      if (externalSignal && typeof externalSignal.addEventListener === 'function') {
        if (externalSignal.aborted) {
          controller.abort();
        } else {
          externalSignal.addEventListener(
            'abort',
            function () {
              controller.abort();
            },
            { once: true },
          );
        }
      }
    }

    var url = state.apiBaseUrl.replace(/\/+$/, '') + path;
    return fetch(url, {
      method: 'POST',
      redirect: 'error',
      headers: {
        'Content-Type': 'application/json',
        'x-wekloop-sdk-key': state.apiKey,
      },
      body: JSON.stringify(body),
      signal: controller ? controller.signal : undefined,
    })
      .then(function (res) {
        var contentType = (res.headers && res.headers.get && res.headers.get('content-type')) || '';
        if (!res.ok) {
          if (contentType.indexOf('application/json') !== -1) {
            return res.json().then(function (data) {
              throw new Error((data && data.message) || 'WekLoop Ads SDK request failed (' + res.status + ')');
            });
          }
          throw new Error('WekLoop Ads SDK request failed (' + res.status + ')');
        }
        return res.json();
      })
      .finally(function () {
        if (timeoutId) clearTimeout(timeoutId);
      });
  }

  function clearElement(el) {
    if (!el) return;
    if (typeof el.replaceChildren === 'function') {
      el.replaceChildren();
      return;
    }
    while (el.firstChild) {
      el.removeChild(el.firstChild);
    }
  }

  function isElementVisuallyRendered(el) {
    if (typeof document !== 'undefined' && document.hidden) return false;
    if (!el || typeof el.getBoundingClientRect !== 'function') return false;
    var rect = el.getBoundingClientRect();
    if (rect.width <= 0 || rect.height <= 0) return false;
    if (typeof window !== 'undefined' && typeof window.getComputedStyle === 'function') {
      var cs = window.getComputedStyle(el);
      if (cs.visibility === 'hidden' || cs.display === 'none' || parseFloat(cs.opacity) < 0.5) {
        return false;
      }
    }
    return true;
  }

  function trackViewability(el, minMs, onQualified) {
    var fired = false;
    var timer = null;
    var visibleSinceMs = null;

    function clearTimer() {
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
      visibleSinceMs = null;
    }

    function nowMs() {
      return typeof performance !== 'undefined' && typeof performance.now === 'function'
        ? performance.now()
        : Date.now();
    }

    function maybeStart() {
      if (fired || timer || !isElementVisuallyRendered(el)) return;
      visibleSinceMs = nowMs();
      timer = setTimeout(function () {
        timer = null;
        if (fired || !isElementVisuallyRendered(el)) return;
        fired = true;
        var elapsed = visibleSinceMs != null ? Math.max(minMs, Math.round(nowMs() - visibleSinceMs)) : minMs;
        cleanup();
        onQualified(elapsed);
      }, minMs);
    }

    var obs = null;
    if (typeof IntersectionObserver === 'function') {
      obs = new IntersectionObserver(
        function (entries) {
          var entry = entries[0];
          if (!entry) return;
          if (entry.isIntersecting && entry.intersectionRatio >= 0.5 && isElementVisuallyRendered(el)) {
            maybeStart();
          } else {
            clearTimer();
          }
        },
        { threshold: [0, 0.5, 1] },
      );
      obs.observe(el);
    }

    function onVisibilityChange() {
      if (typeof document !== 'undefined' && document.hidden) {
        clearTimer();
      } else if (!obs && isElementVisuallyRendered(el)) {
        maybeStart();
      }
    }

    if (typeof document !== 'undefined' && typeof document.addEventListener === 'function') {
      document.addEventListener('visibilitychange', onVisibilityChange);
    }

    function cleanup() {
      clearTimer();
      if (obs) {
        obs.disconnect();
        obs = null;
      }
      if (typeof document !== 'undefined' && typeof document.removeEventListener === 'function') {
        document.removeEventListener('visibilitychange', onVisibilityChange);
      }
    }

    return cleanup;
  }

  function buildTextBlock(badgeText, headline, caption, subColor, accent, isModal) {
    var body = document.createElement('div');
    body.style.cssText = isModal ? 'padding:16px;' : 'flex:1;min-width:0;';

    var badge = document.createElement('div');
    badge.textContent = badgeText;
    badge.style.cssText =
      'font-size:' + (isModal ? '11px' : '10px') +
      ';font-weight:700;letter-spacing:0.04em;text-transform:uppercase;color:' +
      accent + ';margin-bottom:' + (isModal ? '4px' : '2px') + ';';

    var title = document.createElement('div');
    title.textContent = headline;
    title.style.cssText = isModal
      ? 'font-size:18px;font-weight:800;line-height:1.25;'
      : 'font-size:14px;font-weight:700;line-height:1.25;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;';

    var desc = document.createElement('div');
    desc.textContent = caption;
    desc.style.cssText = isModal
      ? 'font-size:13px;color:' + subColor + ';margin-top:6px;line-height:1.45;'
      : 'font-size:12px;color:' + subColor + ';margin-top:2px;line-height:1.35;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;';

    body.appendChild(badge);
    body.appendChild(title);
    body.appendChild(desc);
    return body;
  }

  function createMediaNode(c, isBanner) {
    var safePlaybackUrl = sanitizeHttpsUrl(c.playbackUrl);
    var safeImageUrl = sanitizeHttpsUrl(c.imageUrl);

    if (!isBanner && safePlaybackUrl) {
      var wrap = document.createElement('div');
      wrap.style.cssText = 'position:relative;width:100%;background:#000;overflow:hidden;';

      var video = document.createElement('video');
      if (safeImageUrl) video.poster = safeImageUrl;
      video.muted = true;
      video.loop = true;
      video.playsInline = true;
      video.autoplay = true;
      video.style.cssText = 'width:100%;max-height:300px;object-fit:cover;display:block;';
      var isHls = /\.m3u8(?:$|\?)/i.test(safePlaybackUrl);
      var hlsInstance = null;

      function replaceWithPosterFallback() {
        if (hlsInstance && typeof hlsInstance.destroy === 'function') {
          try {
            hlsInstance.destroy();
          } catch (e) {}
          hlsInstance = null;
        }
        if (safeImageUrl && wrap.parentNode) {
          var fallbackImg = document.createElement('img');
          fallbackImg.src = safeImageUrl;
          fallbackImg.alt = c.advertiserName || 'Sponsored';
          fallbackImg.style.cssText = 'width:100%;max-height:300px;object-fit:cover;display:block;';
          clearElement(wrap);
          wrap.appendChild(fallbackImg);
        } else {
          muteBtn.style.display = 'none';
        }
      }

      video.addEventListener('error', replaceWithPosterFallback);
      wrap.appendChild(video);

      var muteBtn = document.createElement('button');
      muteBtn.type = 'button';
      muteBtn.textContent = 'Unmute';
      muteBtn.style.cssText =
        'position:absolute;bottom:10px;right:10px;background:rgba(0,0,0,0.68);color:#fff;border:1px solid rgba(255,255,255,0.25);border-radius:999px;padding:4px 10px;font-size:11px;font-weight:700;cursor:pointer;';
      muteBtn.addEventListener('click', function (ev) {
        ev.stopPropagation();
        video.muted = !video.muted;
        muteBtn.textContent = video.muted ? 'Unmute' : 'Mute';
      });
      wrap.appendChild(muteBtn);

      if (isHls && !video.canPlayType('application/vnd.apple.mpegurl')) {
        if (typeof window !== 'undefined' && window.Hls && window.Hls.isSupported()) {
          try {
            hlsInstance = new window.Hls({ enableWorker: true });
            hlsInstance.loadSource(safePlaybackUrl);
            hlsInstance.attachMedia(video);
            hlsInstance.on(window.Hls.Events.ERROR, function (_event, errData) {
              if (errData && errData.fatal) replaceWithPosterFallback();
            });
          } catch (e) {
            replaceWithPosterFallback();
          }
        } else {
          replaceWithPosterFallback();
        }
      } else {
        video.src = safePlaybackUrl;
      }
      return wrap;
    }

    if (safeImageUrl) {
      var img = document.createElement('img');
      img.src = safeImageUrl;
      img.alt = c.advertiserName || 'Sponsored';
      img.style.cssText = isBanner
        ? 'width:52px;height:52px;object-fit:cover;border-radius:8px;flex-shrink:0;'
        : 'width:100%;max-height:260px;object-fit:cover;border-radius:8px;display:block;';
      return img;
    }
    return null;
  }

  function renderCreative(container, data, options) {
    var c = data.creative || {};
    var theme = (options && options.theme) || 'dark';
    var isDark = theme === 'dark';
    var bg = isDark ? '#0B0F14' : '#FFFFFF';
    var border = isDark ? 'rgba(255,255,255,0.12)' : '#E2E8F0';
    var fg = isDark ? '#F8FAFC' : '#0F172A';
    var sub = isDark ? '#94A3B8' : '#475569';
    var accent = '#16C765';

    clearElement(container);

    var card = document.createElement('div');
    card.style.cssText =
      'font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:' +
      bg + ';color:' + fg + ';border:1px solid ' + border +
      ';border-radius:12px;overflow:hidden;box-sizing:border-box;display:flex;align-items:center;gap:12px;padding:' +
      (data.format === 'banner' ? '10px 12px' : '14px') + ';max-width:100%;';

    if (data.format === 'native_card') {
      card.style.flexDirection = 'column';
      card.style.alignItems = 'stretch';
    }

    var mediaNode = createMediaNode(c, data.format === 'banner');
    if (mediaNode) card.appendChild(mediaNode);

    var badgeText = data.isTestMode ? 'TEST AD · WekLoop Ads' : 'Sponsored · ' + (c.advertiserName || 'WekLoop');
    card.appendChild(
      buildTextBlock(
        badgeText,
        c.headline || c.advertiserName || 'Sponsored',
        c.caption || '',
        sub,
        accent,
        false,
      ),
    );

    var cta = document.createElement('a');
    cta.href = sanitizeCtaUrl(c.destinationUrl);
    cta.target = '_blank';
    cta.rel = 'noopener noreferrer sponsored';
    cta.textContent = c.ctaLabel || 'Learn More';
    cta.style.cssText =
      'background:' + accent +
      ';color:#07130C;font-size:12px;font-weight:800;text-decoration:none;padding:9px 14px;border-radius:8px;white-space:nowrap;text-align:center;flex-shrink:0;';
    cta.addEventListener('click', function (ev) {
      if (ev && ev.isTrusted === false) return;
      postJson('/ads-sdk/click', { eventToken: data.eventToken }).catch(function () {});
    });
    card.appendChild(cta);

    container.appendChild(card);

    var minMs = data.format === 'interstitial' || data.format === 'rewarded' ? 1500 : 1000;
    return trackViewability(card, minMs, function (durationMs) {
      postJson('/ads-sdk/impression', {
        eventToken: data.eventToken,
        viewDurationMs: durationMs,
      }).catch(function () {});
    });
  }

  function showInterstitial(data, options) {
    var c = data.creative || {};
    var closed = false;
    var impSent = false;

    var overlay = document.createElement('div');
    overlay.style.cssText =
      'position:fixed;inset:0;z-index:2147483647;background:rgba(4,7,11,0.92);display:flex;align-items:center;justify-content:center;padding:16px;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;';

    var modal = document.createElement('div');
    modal.style.cssText =
      'position:relative;width:100%;max-width:400px;background:#0B0F14;color:#F8FAFC;border:1px solid rgba(255,255,255,0.14);border-radius:18px;overflow:hidden;box-shadow:0 24px 64px rgba(0,0,0,0.65);';

    var closeBtn = document.createElement('button');
    var remaining = 3;
    closeBtn.disabled = true;
    closeBtn.textContent = 'Close in ' + remaining + 's';
    closeBtn.style.cssText =
      'position:absolute;top:12px;right:12px;z-index:2;background:rgba(0,0,0,0.65);color:#fff;border:1px solid rgba(255,255,255,0.2);border-radius:999px;padding:6px 12px;font-size:12px;font-weight:700;cursor:not-allowed;';

    var countdown = setInterval(function () {
      if (typeof document !== 'undefined' && document.hidden) return;
      remaining -= 1;
      if (remaining <= 0) {
        clearInterval(countdown);
        closeBtn.disabled = false;
        closeBtn.textContent = '✕ Close';
        closeBtn.style.cursor = 'pointer';
      } else {
        closeBtn.textContent = 'Close in ' + remaining + 's';
      }
    }, 1000);

    var stopViewability = function () {};
    function destroyOverlay() {
      if (closed) return;
      closed = true;
      clearInterval(countdown);
      stopViewability();
      if (overlay.parentNode) overlay.parentNode.removeChild(overlay);
    }

    closeBtn.addEventListener('click', function () {
      if (closeBtn.disabled) return;
      destroyOverlay();
      if (options && typeof options.onClose === 'function') options.onClose();
    });

    modal.appendChild(closeBtn);
    var mediaNode = createMediaNode(c, false);
    if (mediaNode) modal.appendChild(mediaNode);

    var content = buildTextBlock(
      data.isTestMode ? 'TEST FULL SCREEN · WekLoop Ads' : 'Sponsored · ' + (c.advertiserName || 'WekLoop'),
      c.headline || c.advertiserName || 'Sponsored',
      c.caption || '',
      '#94A3B8',
      '#16C765',
      true,
    );

    var cta = document.createElement('a');
    cta.href = sanitizeCtaUrl(c.destinationUrl);
    cta.target = '_blank';
    cta.rel = 'noopener noreferrer sponsored';
    cta.textContent = c.ctaLabel || 'Learn More';
    cta.style.cssText =
      'display:block;margin-top:14px;background:#10B970;color:#07130C;font-size:14px;font-weight:800;text-decoration:none;padding:12px 16px;border-radius:10px;text-align:center;';
    cta.addEventListener('click', function (ev) {
      if (ev && ev.isTrusted === false) return;
      postJson('/ads-sdk/click', { eventToken: data.eventToken }).catch(function () {});
    });
    content.appendChild(cta);
    modal.appendChild(content);
    overlay.appendChild(modal);
    document.body.appendChild(overlay);

    stopViewability = trackViewability(modal, 1500, function (durationMs) {
      if (closed || impSent) return;
      impSent = true;
      postJson('/ads-sdk/impression', {
        eventToken: data.eventToken,
        viewDurationMs: durationMs,
      }).catch(function () {});
    });

    return destroyOverlay;
  }

  function showRewarded(data, options) {
    var c = data.creative || {};
    var rawDur = Number(c.rewardDurationSeconds);
    var totalSeconds =
      Number.isFinite(rawDur) && rawDur >= 5
        ? Math.min(30, Math.round(rawDur))
        : data.isTestMode
          ? 5
          : 10;
    var elapsed = 0;
    var rewardGranted = false;
    var closed = false;
    var impSent = false;
    var openedAtMs = Date.now();

    var overlay = document.createElement('div');
    overlay.style.cssText =
      'position:fixed;inset:0;z-index:2147483647;background:rgba(4,7,11,0.94);display:flex;align-items:center;justify-content:center;padding:16px;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;';

    var modal = document.createElement('div');
    modal.style.cssText =
      'position:relative;width:100%;max-width:420px;background:#0B0F14;color:#F8FAFC;border:1px solid rgba(255,255,255,0.16);border-radius:18px;overflow:hidden;box-shadow:0 24px 64px rgba(0,0,0,0.7);';

    var topBar = document.createElement('div');
    topBar.style.cssText =
      'display:flex;align-items:center;justify-content:space-between;padding:10px 14px;background:rgba(0,0,0,0.5);border-bottom:1px solid rgba(255,255,255,0.08);font-size:12px;font-weight:700;';

    var statusLabel = document.createElement('span');
    statusLabel.textContent = 'Watch ' + totalSeconds + 's to unlock reward';
    statusLabel.style.color = '#D4AF37';

    var closeBtn = document.createElement('button');
    closeBtn.type = 'button';
    closeBtn.textContent = 'Close (forfeit reward)';
    closeBtn.style.cssText =
      'background:rgba(255,255,255,0.1);color:#F8FAFC;border:1px solid rgba(255,255,255,0.2);border-radius:999px;padding:5px 11px;font-size:11px;font-weight:700;cursor:pointer;';

    topBar.appendChild(statusLabel);
    topBar.appendChild(closeBtn);
    modal.appendChild(topBar);

    var progressTrack = document.createElement('div');
    progressTrack.style.cssText = 'width:100%;height:4px;background:rgba(255,255,255,0.1);';
    var progressFill = document.createElement('div');
    progressFill.style.cssText =
      'height:100%;width:0%;background:#16C765;transition:width 0.9s linear;';
    progressTrack.appendChild(progressFill);
    modal.appendChild(progressTrack);

    var mediaNode = createMediaNode(c, false);
    if (mediaNode) modal.appendChild(mediaNode);

    var content = buildTextBlock(
      data.isTestMode ? 'TEST REWARDED · WekLoop Ads' : 'Sponsored Rewarded · ' + (c.advertiserName || 'WekLoop'),
      c.headline || c.advertiserName || 'Sponsored',
      c.caption || '',
      '#94A3B8',
      '#16C765',
      true,
    );

    var cta = document.createElement('a');
    cta.href = sanitizeCtaUrl(c.destinationUrl);
    cta.target = '_blank';
    cta.rel = 'noopener noreferrer sponsored';
    cta.textContent = c.ctaLabel || 'Learn More';
    cta.style.cssText =
      'display:block;margin-top:14px;background:#10B970;color:#07130C;font-size:14px;font-weight:800;text-decoration:none;padding:12px 16px;border-radius:10px;text-align:center;';
    cta.addEventListener('click', function (ev) {
      if (ev && ev.isTrusted === false) return;
      postJson('/ads-sdk/click', { eventToken: data.eventToken }).catch(function () {});
    });
    content.appendChild(cta);
    modal.appendChild(content);
    overlay.appendChild(modal);
    document.body.appendChild(overlay);

    var stopViewability = function () {};
    var countdown = setInterval(function () {
      if (closed || (typeof document !== 'undefined' && document.hidden)) return;
      elapsed += 1;
      var pct = Math.min(100, Math.round((elapsed / totalSeconds) * 100));
      progressFill.style.width = pct + '%';
      var left = totalSeconds - elapsed;
      if (left <= 0) {
        clearInterval(countdown);
        statusLabel.textContent = 'Verifying reward...';
        var watchDurationMs = Math.max(totalSeconds * 1000, Date.now() - openedAtMs);
        postJson('/ads-sdk/reward-complete', {
          eventToken: data.eventToken,
          watchDurationMs: watchDurationMs,
          userId: options && options.userId ? String(options.userId) : undefined,
          customData: options && options.customData ? String(options.customData) : undefined,
        })
          .then(function (ssv) {
            if (closed) return;
            rewardGranted = Boolean(ssv && ssv.verified);
            statusLabel.textContent = rewardGranted ? 'Reward Unlocked' : 'Verification pending';
            statusLabel.style.color = '#10B970';
            closeBtn.textContent = 'Collect & Close';
            closeBtn.style.background = '#10B970';
            closeBtn.style.color = '#07130C';
            closeBtn.style.borderColor = '#10B970';
            if (rewardGranted && options && typeof options.onReward === 'function') {
              options.onReward({
                type: 'wekloop_reward',
                amount: 1,
                adUnitId: data.adUnitId,
                eventToken: data.eventToken,
                rewardReceipt: ssv.rewardReceipt || null,
              });
            }
          })
          .catch(function () {
            if (closed) return;
            statusLabel.textContent = 'Reward verification failed';
            statusLabel.style.color = '#F87171';
            closeBtn.textContent = 'Close';
          });
      } else {
        statusLabel.textContent = 'Watch ' + left + 's to unlock reward';
      }
    }, 1000);

    function destroyOverlay() {
      if (closed) return;
      closed = true;
      clearInterval(countdown);
      stopViewability();
      if (overlay.parentNode) overlay.parentNode.removeChild(overlay);
    }

    closeBtn.addEventListener('click', function () {
      destroyOverlay();
      if (options && typeof options.onClose === 'function') {
        options.onClose(rewardGranted);
      }
    });

    stopViewability = trackViewability(modal, 1500, function (durationMs) {
      if (closed || impSent) return;
      impSent = true;
      postJson('/ads-sdk/impression', {
        eventToken: data.eventToken,
        viewDurationMs: durationMs,
      }).catch(function () {});
    });

    return destroyOverlay;
  }

  var WekLoopAds = {
    _sanitizeHttpsUrl: sanitizeHttpsUrl,
    _sanitizeCtaUrl: sanitizeCtaUrl,
    _validateApiBaseUrl: validateApiBaseUrl,

    init: function (config) {
      if (!config || !config.apiKey) {
        throw new Error('WekLoopAds.init requires apiKey');
      }
      state.apiKey = String(config.apiKey).trim();
      state.apiBaseUrl = validateApiBaseUrl(config.apiBaseUrl || DEFAULT_API_BASE);
      state.country = config.country ? String(config.country).trim().toUpperCase() : null;
      state.initialized = true;
    },

    showRewarded: function (options) {
      if (!options || !options.adUnitId) {
        return Promise.reject(new Error('WekLoopAds.showRewarded requires options.adUnitId'));
      }
      return postJson(
        '/ads-sdk/request',
        {
          adUnitId: options.adUnitId,
          country: options.country || state.country || undefined,
        },
        options.signal,
      )
        .then(function (data) {
          if (!data.fill) {
            if (typeof options.onNoFill === 'function') {
              options.onNoFill(data.reason || 'no_fill', Boolean(data.fallbackToAdMob));
            }
            return data;
          }
          if (options.signal && options.signal.aborted) return data;
          var cleanup = showRewarded(data, options);
          if (typeof options.onCleanup === 'function') options.onCleanup(cleanup);
          if (typeof options.onFill === 'function') options.onFill(data);
          return data;
        })
        .catch(function (err) {
          if (options.signal && options.signal.aborted) {
            return { fill: false, reason: 'aborted', fallbackToAdMob: false };
          }
          if (typeof options.onNoFill === 'function') {
            options.onNoFill(err.message || 'error', true);
          }
          return { fill: false, reason: 'error', fallbackToAdMob: true };
        });
    },

    mount: function (target, options) {
      var el = typeof target === 'string' ? document.querySelector(target) : target;
      if (!el) return Promise.reject(new Error('WekLoopAds.mount target element not found'));
      if (!options || !options.adUnitId) {
        return Promise.reject(new Error('WekLoopAds.mount requires options.adUnitId'));
      }
      var requestedFormat = options.format || null;
      return postJson(
        '/ads-sdk/request',
        {
          adUnitId: options.adUnitId,
          country: options.country || state.country || undefined,
        },
        options.signal,
      )
        .then(function (data) {
          if (options.signal && options.signal.aborted) return data;
          if (!data.fill) {
            if (typeof options.onNoFill === 'function') {
              options.onNoFill(data.reason || 'no_fill', Boolean(data.fallbackToAdMob));
            }
            return data;
          }
          var cleanup;
          // Prevent server-returned format from escalating an inline banner/in-feed slot into a full-screen takeover.
          if (requestedFormat === 'rewarded') {
            cleanup = showRewarded(data, options);
          } else if (requestedFormat === 'interstitial') {
            cleanup = showInterstitial(data, options);
          } else if (!requestedFormat && (data.format === 'interstitial' || data.format === 'rewarded')) {
            if (typeof options.onNoFill === 'function') {
              options.onNoFill('format_mismatch', Boolean(data.fallbackToAdMob));
            }
            return { fill: false, reason: 'format_mismatch', fallbackToAdMob: Boolean(data.fallbackToAdMob) };
          } else {
            cleanup = renderCreative(el, data, options);
          }
          if (typeof options.onCleanup === 'function' && typeof cleanup === 'function') {
            options.onCleanup(cleanup);
          }
          if (typeof options.onFill === 'function') options.onFill(data);
          return data;
        })
        .catch(function (err) {
          if (options.signal && options.signal.aborted) {
            return { fill: false, reason: 'aborted', fallbackToAdMob: false };
          }
          if (typeof options.onNoFill === 'function') {
            options.onNoFill(err.message || 'error', true);
          }
          return { fill: false, reason: 'error', fallbackToAdMob: true };
        });
    },
  };

  global.WekLoopAds = WekLoopAds;
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = WekLoopAds;
  }
})(typeof window !== 'undefined' ? window : globalThis);
