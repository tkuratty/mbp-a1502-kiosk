// h264only: YouTube に「VP8 / VP9 / AV1 は再生できない」と答え、H.264（avc1）を選ばせる。
// A1502 の GPU（Haswell / Broadwell）がハードウェアでデコードできるのは H.264 だけなので、
// こうすると CPU の負荷・発熱・電池の消費が大きく減る（そのかわり 1440p / 4K は選べなくなる）。
// 音声（Opus / AAC）には手を出さない。
(() => {
  'use strict';

  const BLOCKED = /\b(vp0?8|vp0?9|av01)\b/i;
  const isBlocked = (type) => typeof type === 'string' && BLOCKED.test(type);

  // MediaSource.isTypeSupported（YouTube が最初に聞く）
  if (window.MediaSource && typeof MediaSource.isTypeSupported === 'function') {
    const orig = MediaSource.isTypeSupported.bind(MediaSource);
    MediaSource.isTypeSupported = (type) => (isBlocked(type) ? false : orig(type));
  }

  // HTMLMediaElement.prototype.canPlayType
  const origCanPlay = HTMLMediaElement.prototype.canPlayType;
  HTMLMediaElement.prototype.canPlayType = function (type) {
    return isBlocked(type) ? '' : origCanPlay.call(this, type);
  };

  // navigator.mediaCapabilities.decodingInfo
  const mc = navigator.mediaCapabilities;
  if (mc && typeof mc.decodingInfo === 'function') {
    const origInfo = mc.decodingInfo.bind(mc);
    mc.decodingInfo = (config) => {
      const type = config && config.video && config.video.contentType;
      if (isBlocked(type)) {
        return Promise.resolve({ supported: false, smooth: false, powerEfficient: false });
      }
      return origInfo(config);
    };
  }
})();
