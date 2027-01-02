window.__liveEq = null;
window.liveEqStart = async function (gains) {
  const stream = await navigator.mediaDevices.getDisplayMedia({
    video: true,
    audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false },
    preferCurrentTab: false,
    selfBrowserSurface: 'exclude',
    systemAudio: 'include',
    suppressLocalAudioPlayback: true,
  });
  const audioTracks = stream.getAudioTracks();
  if (!audioTracks.length) {
    stream.getTracks().forEach(t => t.stop());
    throw new Error('No audio shared. Pick a tab and tick Share tab audio.');
  }
  const ctx = new AudioContext({ sampleRate: 48000 });
  const source = ctx.createMediaStreamSource(new MediaStream(audioTracks));
  const freqs = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
  let node = source;
  const filters = freqs.map((f, i) => {
    const filter = ctx.createBiquadFilter();
    filter.type = i === 0 ? 'lowshelf' : (i === freqs.length - 1 ? 'highshelf' : 'peaking');
    filter.frequency.value = f;
    filter.Q.value = 1.0;
    filter.gain.value = gains[i] || 0;
    node.connect(filter);
    node = filter;
    return filter;
  });
  const comp = ctx.createDynamicsCompressor();
  comp.threshold.value = -0.6;
  node.connect(comp);
  comp.connect(ctx.destination);
  window.__liveEq = { ctx, stream, filters };
  audioTracks[0].onended = () => window.liveEqStop();
  return 'live';
};
window.liveEqSetGains = function (gains) {
  if (!window.__liveEq) return;
  window.__liveEq.filters.forEach((f, i) => { f.gain.value = gains[i] || 0; });
};
window.liveEqStop = function () {
  if (!window.__liveEq) return;
  window.__liveEq.stream.getTracks().forEach(t => t.stop());
  window.__liveEq.ctx.close();
  window.__liveEq = null;
};
