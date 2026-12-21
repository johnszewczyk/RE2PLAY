const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const web = fs.readFileSync(path.join(__dirname, '../Sources/RE2PLAY/WebContent.swift'), 'utf8');
const source = web.slice(web.indexOf('function setPlayerIcon('), web.indexOf('window.setBGMInfo ='))
  + web.slice(web.indexOf('function clearInspection('), web.indexOf('function trackText('))
  + web.slice(web.indexOf('function syncMode('), web.indexOf('function toggleReverb('))
  + web.slice(web.indexOf('function selectTrack('), web.indexOf('// High-precision smooth'));
const classes = () => {
  const set = new Set();
  return {
    contains: key => set.has(key),
    toggle(key, enabled) { enabled ? set.add(key) : set.delete(key); }
  };
};
const element = () => ({
  textContent: '', innerHTML: '', dataset: {}, classList: classes(),
  scrollIntoView() {}, style: { setProperty() {} }, setAttribute(key, value) { this[key] = value; }
});
const elements = new Map();
const byId = id => {
  if (!elements.has(id)) elements.set(id, element());
  return elements.get(id);
};
const circle = element();
const tracks = [
  { name: 'MAIN0A', title: "Sherry's Theme", trackNumber: '0A' },
  { name: 'MAIN0C', title: 'Secure Place', trackNumber: '0C' },
  { name: 'MAIN0D', title: 'Next cue', trackNumber: '0D' }
];
const rows = tracks.map(t => ({
  ...element(), dataset: { name: t.name, code: t.trackNumber }, querySelector: () => null,
}));
const ui = vm.createContext({
  window: {}, document: { getElementById: byId, querySelector: () => circle, querySelectorAll: () => rows },
  tracks, selectedTrack: null, currentTrack: null, isPlaying: false, isLoading: false, isSeeking: false,
  currentMode: 'bgm', reverbEnabled: false, loopEnabled: false, eqEnabled: true, eqGains: [],
  loopStartSec: 0, loopEndSec: 0, lastPlaybackSync: {}, performance: { now: () => 0 },
  send: (channel, payload) => actions.push([channel, payload?.name]), formatTime: () => '0:00',
  listeningCursor: { select() {} }, updateEqUI() {},
});
const actions = [];
vm.runInContext(source, ui);
const native = (trackName, isPlaying = true) => ui.window.updatePlaybackState({
  trackName, isPlaying, isLoading: false, mode: 'bgm', duration: 25, currentTime: 3,
  playbackStatus: 'Playing', loopEnabled: false
});

ui.selectTrack(tracks[1]);
native('MAIN0C');
ui.selectTrack(tracks[0]);
assert.equal(byId('trackTitle').textContent, "Sherry's Theme");
assert.equal(byId('nowTitle').textContent, 'Secure Place');
assert.equal(byId('nowCode').textContent, '0C');
assert.equal(circle['aria-label'], 'Pause now-playing track');
assert.equal(byId('inspectPlaying').hidden, false);
assert.equal(byId('playBtnText').textContent, 'Play inspected track');
ui.togglePlaySelected();
assert.deepEqual(actions.at(-1), ['play', 'MAIN0A'], 'Inspection Play must not pause Secure Place');
assert.equal(byId('nowTitle').textContent, 'Secure Place', 'Only native playback can change Now Playing');

native('MAIN0D');
assert.equal(byId('nowTitle').textContent, 'Next cue');
assert.equal(byId('trackTitle').textContent, "Sherry's Theme");
native('MAIN0C');
assert.equal(byId('nowTitle').textContent, 'Secure Place');
assert.equal(byId('trackTitle').textContent, "Sherry's Theme");
ui.inspectPlayingTrack();
assert.equal(byId('trackTitle').textContent, 'Secure Place');
assert.equal(byId('inspectPlaying').hidden, true);
assert.equal(byId('playBtnText').textContent, 'Pause inspected track');
ui.togglePlaySelected();
assert.deepEqual(actions.at(-1), ['togglePlayPause', undefined]);
console.log('Inspector independent from transport; native next/previous and Inspect Now Playing passed.');

native('MAIN0C', false);
assert.equal(byId('playBtnText').textContent, 'Resume inspected track');
ui.togglePlaySelected();
assert.deepEqual(actions.at(-1), ['togglePlayPause', undefined]);
ui.window.updatePlaybackState({trackName: '', mode: 'sap', duration: 0, isPlaying: false});
assert.equal(byId('nowTitle').textContent, 'No track');
assert.equal(byId('scrubber').disabled, true);
assert.equal(byId('inspectPlay').disabled, true);
assert.equal(byId('exportButton').disabled, true);
assert.equal(byId('reverbToggle').disabled, true);
assert.equal(byId('scrubberLoopRegion').style.display, 'none');
