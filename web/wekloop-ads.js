(function (global) {
  'use strict';

  var DEFAULT_API_BASE = 'https://api.wekloop.com/v1';
  var state = {
    apiKey: null,
    apiBaseUrl: DEFAULT_API_BASE,
    country: null,
    initialized: false,
  };

  function postJson(path, body) {
    if (!state.apiKey) {
      return Promise.reject(new Error('WekLoopAds.init({ apiKey }) must be called first.'));
    }
    return fetch(state.apiBaseUrl.replace(/\/$/, '') + path, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-wekloop-sdk-key': state.apiKey,
      },
      body: JSON.stringify(body),
    }).then(function (res) {
      return res.json().then(function (data) {
        if (!res.ok) {
          throw new Error((data && data.message) || 'WekLoop Ads SDK request failed (' + res.status + ')');
        }
        return data;
      });
    });
  }

  function escapeText(str) {
    var div = document.createElement('div');
    div.textContent = str == null ? '' : String(str);
    return div.innerHTML;
  }

  function trackViewability(el, minMs, onQualified) {
    var fired = false;
    var timer = null;

    function clearTimer() {
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
    }

    if (typeof IntersectionObserver !== 'function') {
      timer = setTimeout(function () {
        if (!fired) {
          fired = true;
          onQualified(minMs);
        }
      }, minMs);
      return clearTimer;
    }

    var obs = new IntersectionObserver(
      function (entries) {
        var entry = entries[0];
        if (!entry) return;
        if (entry.isIntersecting && entry.intersectionRatio >= 0.5) {
          if (!timer && !fired) {
            timer = setTimeout(function () {
              if (!fired) {
                fired = true;
                obs.disconnect();
                onQualified(minMs);
              }
            }, minMs);
          }
        } else {
          clearTimer();
        }
      },
      { threshold: [0, 0.5, 1] },
    );
    obs.observe(el);
    return function () {
      clearTimer();
      obs.disconnect();
    };
  }

  function createMediaNode(c, isBanner) {
    if (!isBanner && c.playbackUrl) {
      var wrap = document.createElement('div');
      wrap.style.cssText = 'position:relative;width:100%;background:#000;overflow:hidden;';

      var video = document.createElement('video');
      video.src = c.playbackUrl;
      if (c.imageUrl) video.poster = c.imageUrl;
      video.muted = true;
      video.loop = true;
      video.playsInline = true;
      video.autoplay = true;
      video.style.cssText = 'width:100%;max-height:300px;object-fit:cover;display:block;';
      video.addEventListener('error', function () {
        if (c.imageUrl && wrap.parentNode) {
          var fallbackImg = document.createElement('img');
          fallbackImg.src = c.imageUrl;
          fallbackImg.alt = c.advertiserName || 'Sponsored';
          fallbackImg.style.cssText = 'width:100%;max-height:300px;object-fit:cover;display:block;';
          wrap.innerHTML = '';
          wrap.appendChild(fallbackImg);
        }
      });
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
      return wrap;
    }

    if (c.imageUrl) {
      var img = document.createElement('img');
      img.src = c.imageUrl;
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

    container.innerHTML = '';

    var card = document.createElement('div');
    card.style.cssText =
      'font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:' +
      bg +
      ';color:' +
      fg +
      ';border:1px solid ' +
      border +
      ';border-radius:12px;overflow:hidden;box-sizing:border-box;display:flex;align-items:center;gap:12px;padding:' +
      (data.format === 'banner' ? '10px 12px' : '14px') +
      ';max-width:100%;';

    if (data.format === 'native_card') {
      card.style.flexDirection = 'column';
      card.style.alignItems = 'stretch';
    }

    var mediaNode = createMediaNode(c, data.format === 'banner');
    if (mediaNode) card.appendChild(mediaNode);

    var body = document.createElement('div');
    body.style.cssText = 'flex:1;min-width:0;';
    var badgeText = data.isTestMode ? 'TEST AD · WekLoop Ads' : 'Sponsored · ' + (c.advertiserName || 'WekLoop');
    body.innerHTML =
      '<div style="font-size:10px;font-weight:700;letter-spacing:0.04em;text-transform:uppercase;color:' +
      accent +
      ';margin-bottom:2px;">' +
      escapeText(badgeText) +
      '</div>' +
      '<div style="font-size:14px;font-weight:700;line-height:1.25;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">' +
      escapeText(c.headline || c.advertiserName || 'Sponsored') +
      '</div>' +
      '<div style="font-size:12px;color:' +
      sub +
      ';margin-top:2px;line-height:1.35;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;">' +
      escapeText(c.caption || '') +
      '</div>';
    card.appendChild(body);

    var cta = document.createElement('a');
    cta.href = c.destinationUrl || 'https://wekloop.com';
    cta.target = '_blank';
    cta.rel = 'noopener noreferrer sponsored';
    cta.textContent = c.ctaLabel || 'Learn More';
    cta.style.cssText =
      'background:' +
      accent +
      ';color:#07130C;font-size:12px;font-weight:800;text-decoration:none;padding:9px 14px;border-radius:8px;white-space:nowrap;text-align:center;flex-shrink:0;';
    cta.addEventListener('click', function () {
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

    closeBtn.addEventListener('click', function () {
      if (closeBtn.disabled) return;
      clearInterval(countdown);
      if (overlay.parentNode) overlay.parentNode.removeChild(overlay);
      if (options && typeof options.onClose === 'function') options.onClose();
    });

    modal.appendChild(closeBtn);
    var mediaNode = createMediaNode(c, false);
    if (mediaNode) modal.appendChild(mediaNode);

    var content = document.createElement('div');
    content.style.cssText = 'padding:16px;';
    content.innerHTML =
      '<div style="font-size:11px;font-weight:700;text-transform:uppercase;color:#16C765;margin-bottom:4px;">' +
      escapeText(data.isTestMode ? 'TEST FULL SCREEN · WekLoop Ads' : 'Sponsored · ' + (c.advertiserName || 'WekLoop')) +
      '</div>' +
      '<div style="font-size:18px;font-weight:800;line-height:1.25;">' +
      escapeText(c.headline || c.advertiserName || 'Sponsored') +
      '</div>' +
      '<div style="font-size:13px;color:#94A3B8;margin-top:6px;line-height:1.45;">' +
      escapeText(c.caption || '') +
      '</div>';

    var cta = document.createElement('a');
    cta.href = c.destinationUrl || 'https://wekloop.com';
    cta.target = '_blank';
    cta.rel = 'noopener noreferrer sponsored';
    cta.textContent = c.ctaLabel || 'Learn More';
    cta.style.cssText =
      'display:block;margin-top:14px;background:#16C765;color:#07130C;font-size:14px;font-weight:800;text-decoration:none;padding:12px 16px;border-radius:10px;text-align:center;';
    cta.addEventListener('click', function () {
      postJson('/ads-sdk/click', { eventToken: data.eventToken }).catch(function () {});
    });
    content.appendChild(cta);
    modal.appendChild(content);
    overlay.appendChild(modal);
    document.body.appendChild(overlay);

    setTimeout(function () {
      postJson('/ads-sdk/impression', {
        eventToken: data.eventToken,
        viewDurationMs: 1600,
      }).catch(function () {});
    }, 1500);
  }

  function showRewarded(data, options) {
    var c = data.creative || {};
    var totalSeconds = 5;
    var elapsed = 0;
    var rewardGranted = false;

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

    var content = document.createElement('div');
    content.style.cssText = 'padding:16px;';
    content.innerHTML =
      '<div style="font-size:11px;font-weight:700;text-transform:uppercase;color:#16C765;margin-bottom:4px;">' +
      escapeText(data.isTestMode ? 'TEST REWARDED · WekLoop Ads' : 'Sponsored Rewarded · ' + (c.advertiserName || 'WekLoop')) +
      '</div>' +
      '<div style="font-size:18px;font-weight:800;line-height:1.25;">' +
      escapeText(c.headline || c.advertiserName || 'Sponsored') +
      '</div>' +
      '<div style="font-size:13px;color:#94A3B8;margin-top:6px;line-height:1.45;">' +
      escapeText(c.caption || '') +
      '</div>';

    var cta = document.createElement('a');
    cta.href = c.destinationUrl || 'https://wekloop.com';
    cta.target = '_blank';
    cta.rel = 'noopener noreferrer sponsored';
    cta.textContent = c.ctaLabel || 'Learn More';
    cta.style.cssText =
      'display:block;margin-top:14px;background:#16C765;color:#07130C;font-size:14px;font-weight:800;text-decoration:none;padding:12px 16px;border-radius:10px;text-align:center;';
    cta.addEventListener('click', function () {
      postJson('/ads-sdk/click', { eventToken: data.eventToken }).catch(function () {});
    });
    content.appendChild(cta);
    modal.appendChild(content);
    overlay.appendChild(modal);
    document.body.appendChild(overlay);

    var countdown = setInterval(function () {
      elapsed += 1;
      var pct = Math.min(100, Math.round((elapsed / totalSeconds) * 100));
      progressFill.style.width = pct + '%';
      var left = totalSeconds - elapsed;
      if (left <= 0) {
        clearInterval(countdown);
        rewardGranted = true;
        statusLabel.textContent = 'Reward Unlocked';
        statusLabel.style.color = '#16C765';
        closeBtn.textContent = 'Collect & Close';
        closeBtn.style.background = '#16C765';
        closeBtn.style.color = '#07130C';
        closeBtn.style.borderColor = '#16C765';
        if (options && typeof options.onReward === 'function') {
          options.onReward({
            type: 'wekloop_reward',
            amount: 1,
            adUnitId: data.adUnitId,
            eventToken: data.eventToken,
          });
        }
      } else {
        statusLabel.textContent = 'Watch ' + left + 's to unlock reward';
      }
    }, 1000);

    closeBtn.addEventListener('click', function () {
      clearInterval(countdown);
      if (overlay.parentNode) overlay.parentNode.removeChild(overlay);
      if (options && typeof options.onClose === 'function') {
        options.onClose(rewardGranted);
      }
    });

    setTimeout(function () {
      postJson('/ads-sdk/impression', {
        eventToken: data.eventToken,
        viewDurationMs: 1600,
      }).catch(function () {});
    }, 1500);
  }

  var WekLoopAds = {
    init: function (config) {
      if (!config || !config.apiKey) {
        throw new Error('WekLoopAds.init requires apiKey');
      }
      state.apiKey = config.apiKey;
      state.apiBaseUrl = config.apiBaseUrl || DEFAULT_API_BASE;
      state.country = config.country || null;
      state.initialized = true;
    },

    showRewarded: function (options) {
      if (!options || !options.adUnitId) {
        return Promise.reject(new Error('WekLoopAds.showRewarded requires options.adUnitId'));
      }
      return postJson('/ads-sdk/request', {
        adUnitId: options.adUnitId,
        country: options.country || state.country || undefined,
      })
        .then(function (data) {
          if (!data.fill) {
            if (typeof options.onNoFill === 'function') {
              options.onNoFill(data.reason || 'no_fill', Boolean(data.fallbackToAdMob));
            }
            return data;
          }
          showRewarded(data, options);
          if (typeof options.onFill === 'function') options.onFill(data);
          return data;
        })
        .catch(function (err) {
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
      return postJson('/ads-sdk/request', {
        adUnitId: options.adUnitId,
        country: options.country || state.country || undefined,
      })
        .then(function (data) {
          if (!data.fill) {
            if (typeof options.onNoFill === 'function') {
              options.onNoFill(data.reason || 'no_fill', Boolean(data.fallbackToAdMob));
            }
            return data;
          }
          if (options.format === 'rewarded' || data.format === 'rewarded') {
            showRewarded(data, options);
          } else if (options.format === 'interstitial' || data.format === 'interstitial') {
            showInterstitial(data, options);
          } else {
            renderCreative(el, data, options);
          }
          if (typeof options.onFill === 'function') options.onFill(data);
          return data;
        })
        .catch(function (err) {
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
