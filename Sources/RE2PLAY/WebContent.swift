import Foundation

/// Embedded, self-contained HTML/CSS/JavaScript bundle for RE2PLAY's minimalist darkmode WebKit interface.
enum WebContent {
    static func html() -> String {
        return #"""
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>RE2PLAY</title>
<style>
:root {
  --bg-app: #0f1012;
  --bg-sidebar: #141518;
  --bg-card: #191a1f;
  --bg-card-hover: #1f2127;
  --bg-active: #252830;
  --border: rgba(255, 255, 255, 0.07);
  --border-subtle: rgba(255, 255, 255, 0.04);
  --border-focus: rgba(255, 255, 255, 0.25);
  --text-main: #f2f3f5;
  --text-muted: #b1b6c0;
  --text-sub: #969caa;
  --accent: #38bdf8;
  --accent-cyan: #38bdf8;
  --accent-glow: rgba(56, 189, 248, 0.4);
  --accent-soft: rgba(56, 189, 248, 0.12);
  --accent-dim: rgba(56, 189, 248, 0.25);
  --accent-pill: rgba(56, 189, 248, 0.08);
  --font-sans: -apple-system, BlinkMacSystemFont, "SF Pro Text", "SF Pro Display", -apple-system-body, sans-serif;
  --font-mono: "SF Mono", Menlo, Monaco, Consolas, monospace;
}

* { box-sizing: border-box; margin: 0; padding: 0; user-select: none; }
html, body {
  height: 100%;
  width: 100%;
  overflow: hidden;
  font-family: var(--font-sans);
  background: var(--bg-app);
  color: var(--text-main);
  -webkit-font-smoothing: antialiased;
}

body {
  display: flex;
  flex-direction: column;
}

/* Scrollbars */
::-webkit-scrollbar { width: 5px; height: 5px; }
::-webkit-scrollbar-track { background: transparent; }
::-webkit-scrollbar-thumb { background: rgba(255, 255, 255, 0.1); border-radius: 3px; }
::-webkit-scrollbar-thumb:hover { background: rgba(255, 255, 255, 0.2); }

/* Minimal Top Bar */
header {
  height: 46px;
  background: var(--bg-sidebar);
  border-bottom: 1px solid var(--border);
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 16px;
  flex-shrink: 0;
}
.brand {
  display: flex;
  align-items: center;
  gap: 10px;
}
.brand-name {
  font-size: 13px;
  font-weight: 600;
  letter-spacing: -0.2px;
}
.brand-badge {
  font-size: 10px;
  font-family: var(--font-mono);
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border: 1px solid var(--accent-dim);
  padding: 2px 7px;
  border-radius: 4px;
  letter-spacing: 0.5px;
  font-weight: 600;
}
.header-actions {
  display: flex;
  align-items: center;
  gap: 8px;
}
.btn-ghost {
  background: transparent;
  border: 1px solid var(--border);
  color: var(--text-muted);
  font-size: 11px;
  font-weight: 500;
  padding: 4px 10px;
  border-radius: 5px;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  transition: all 0.12s ease;
}
.btn-ghost:hover {
  background: var(--bg-card);
  color: var(--text-main);
  border-color: var(--border-focus);
}

/* Workspace */
.workspace {
  display: flex;
  flex: 1;
  width: 100%;
  min-height: 0;
  overflow: hidden;
  position: relative;
}

/* Sidebar */
.sidebar {
  width: 20%;
  min-width: min(228px, 34vw);
  max-width: 45%;
  background: var(--bg-sidebar);
  border-right: 1px solid var(--border);
  display: flex;
  flex-direction: column;
  flex-shrink: 0;
  position: relative;
}
.sidebar-resizer {
  width: 6px;
  margin-left: -3px;
  margin-right: -3px;
  cursor: col-resize;
  background: transparent;
  position: relative;
  z-index: 25;
  flex-shrink: 0;
  transition: background 0.15s ease;
}
.sidebar-resizer:hover, .sidebar-resizer.active {
  background: var(--accent-cyan);
  box-shadow: 0 0 8px var(--accent-glow);
}
.sidebar-search {
  padding: 10px 12px 6px 12px;
}
.search-input-wrap {
  position: relative;
  display: flex;
  align-items: center;
}
.search-input-wrap svg {
  position: absolute;
  left: 9px;
  width: 13px;
  height: 13px;
  fill: var(--text-sub);
}
.search-input {
  width: 100%;
  background: var(--bg-card);
  border: 1px solid var(--border);
  color: var(--text-main);
  padding: 6px 8px 6px 28px;
  border-radius: 6px;
  font-size: 12px;
  outline: none;
  transition: border-color 0.12s;
}
.search-input:focus { border-color: var(--accent-cyan); box-shadow: 0 0 8px var(--accent-soft); }
.search-input::placeholder { color: var(--text-sub); }

.category-bar {
  display: flex;
  flex-wrap: wrap;
  flex-shrink: 0;
  gap: 4px;
  padding: 6px 12px;
  border-bottom: 1px solid var(--border-subtle);
  overflow-x: auto;
}
.cat-btn {
  font-size: 11px;
  font-weight: 500;
  padding: 3px 8px;
  border-radius: 5px;
  background: transparent;
  color: var(--text-muted);
  border: 1px solid transparent;
  cursor: pointer;
  white-space: nowrap;
  transition: all 0.12s;
}
.cat-btn:hover { color: var(--text-main); }
.cat-btn.active {
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border-color: var(--accent-dim);
}

.track-list {
  flex: 1;
  overflow-y: auto;
  padding: 4px;
}
.track-row {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 6px 8px;
  border-radius: 6px;
  border-left: 2px solid transparent;
  cursor: pointer;
  transition: transform 0.16s cubic-bezier(0.16, 1, 0.3, 1),
              background 0.16s ease,
              border-left-color 0.16s ease,
              box-shadow 0.16s ease;
  animation: rowFadeIn 0.22s cubic-bezier(0.16, 1, 0.3, 1) backwards;
}
@keyframes rowFadeIn {
  from { opacity: 0; transform: translateY(4px); }
  to { opacity: 1; transform: translateY(0); }
}
.track-row:hover {
  background: var(--bg-card);
  transform: translateX(3px);
}
.track-row:active {
  transform: translateX(3px) scale(0.99);
}
.track-row.selected {
  background: var(--bg-active);
  border-left-color: var(--accent-cyan);
  box-shadow: inset 3px 0 10px rgba(56, 189, 248, 0.12);
}
.track-row.selected .track-num {
  color: var(--accent-cyan);
}
.track-play-box {
  width: 24px;
  height: 24px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  position: relative;
  cursor: pointer;
}
.track-num {
  font-family: var(--font-mono);
  font-size: 10.5px;
  font-weight: 600;
  color: var(--text-sub);
  text-align: center;
  transition: opacity 0.12s ease;
}
.track-item-btn {
  position: absolute;
  top: 0; left: 0; width: 100%; height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 4px;
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border: 1px solid var(--accent-dim);
  cursor: pointer;
  opacity: 0;
  pointer-events: none;
  transition: opacity 0.15s cubic-bezier(0.16, 1, 0.3, 1),
              background 0.15s ease,
              transform 0.12s cubic-bezier(0.16, 1, 0.3, 1);
}
.track-item-btn * {
  pointer-events: none;
}
.track-item-btn svg {
  width: 11px;
  height: 11px;
  fill: currentColor;
}
.track-play-box:hover .track-item-btn,
.track-row:hover .track-item-btn {
  opacity: 1;
  pointer-events: auto;
}
.track-play-box:hover .track-num,
.track-row:hover .track-num {
  opacity: 0;
}
.track-row.playing .track-num,
.track-row.loading .track-num {
  display: none;
}

/* Dancing Equalizer in Sidebar Rows */
.playing-eq-box {
  position: absolute;
  top: 0; left: 0; width: 100%; height: 100%;
  display: flex;
  align-items: flex-end;
  justify-content: center;
  gap: 2px;
  padding-bottom: 5px;
  pointer-events: none;
  opacity: 1;
  transition: opacity 0.15s ease;
}
.eq-bar {
  width: 2.5px;
  background: var(--accent-cyan);
  border-radius: 1px;
  box-shadow: 0 0 6px var(--accent-glow);
}
.bar-1 { animation: eqJump1 0.75s ease-in-out infinite alternate; }
.bar-2 { animation: eqJump2 0.55s ease-in-out infinite alternate; }
.bar-3 { animation: eqJump3 0.85s ease-in-out infinite alternate; }
.bar-4 { animation: eqJump4 0.65s ease-in-out infinite alternate; }

@keyframes eqJump1 { 0% { height: 3px; } 100% { height: 14px; } }
@keyframes eqJump2 { 0% { height: 14px; } 100% { height: 5px; } }
@keyframes eqJump3 { 0% { height: 6px; } 100% { height: 16px; } }
@keyframes eqJump4 { 0% { height: 12px; } 100% { height: 4px; } }

.track-row.playing .playing-eq-box {
  opacity: 1;
}
.track-row.playing .track-item-btn {
  opacity: 0;
  pointer-events: none;
  background: var(--accent-cyan);
  color: #080d14;
  box-shadow: 0 0 10px var(--accent-glow);
}
.track-row.playing:hover .playing-eq-box {
  opacity: 0;
}
.track-row.playing:hover .track-item-btn {
  opacity: 1;
  pointer-events: auto;
}
.track-row.playing .track-name {
  color: var(--accent-cyan);
  font-weight: 600;
}
.track-row.loading .track-item-btn {
  opacity: 1;
  pointer-events: auto;
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border: 1px solid var(--accent-dim);
}
.track-row.playing .track-item-btn:hover,
.track-item-btn:hover {
  transform: scale(1.08);
  background: var(--accent-cyan);
  color: #080d14;
  box-shadow: 0 0 12px var(--accent-glow);
}
@keyframes spin {
  0% { transform: rotate(0deg); }
  100% { transform: rotate(360deg); }
}
.spin {
  animation: spin 0.75s linear infinite;
  transform-origin: center;
}
.track-meta {
  flex: 1;
  min-width: 0;
  overflow: hidden;
}
.track-name {
  font-size: 12px;
  font-weight: 500;
  color: var(--text-main);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.track-info-sub {
  font-size: 10px;
  color: var(--text-sub);
  display: flex;
  align-items: center;
  gap: 5px;
  margin-top: 1px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.sap-badge {
  font-size: 8.5px;
  font-weight: 700;
  padding: 0 4px;
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border: 1px solid var(--accent-dim);
  border-radius: 3px;
}

/* Main Content Area */
.main-content {
  flex: 1;
  min-width: 0;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  padding: 14px 16px;
  gap: 12px;
}

/* Track Header Card */
.track-header {
  background: var(--bg-card);
  border: 1px solid var(--border);
  border-radius: 10px;
  padding: 20px;
  display: flex;
  flex-direction: column;
  gap: 12px;
}
.header-top {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 16px;
  flex-wrap: wrap;
}
.title-area {
  flex: 1;
  min-width: 200px;
}
.inspector-toolbar {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 7px;
  min-height: 18px;
}
.inspector-caption, .now-playing-caption {
  font-size: 9px;
  font-weight: 650;
  letter-spacing: .65px;
  text-transform: uppercase;
  color: var(--text-muted);
}
.inspect-playing {
  border: 1px solid var(--accent-dim);
  border-radius: 4px;
  background: var(--accent-soft);
  color: var(--accent-cyan);
  font: inherit;
  font-size: 10px;
  padding: 1px 6px;
  cursor: pointer;
}
.inspect-playing:hover { color: white; }
.track-badge-tag {
  font-size: 10.5px;
  font-weight: 600;
  font-family: var(--font-mono);
  color: var(--accent-cyan);
  text-transform: uppercase;
  letter-spacing: 0.5px;
}
.track-main-title {
  font-size: 20px;
  font-weight: 600;
  letter-spacing: -0.3px;
  margin: 4px 0 6px 0;
  color: #fff;
}
.track-location-meta {
  font-size: 12px;
  color: var(--text-muted);
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}
.track-notes-text {
  font-size: 12px;
  color: var(--text-muted);
  line-height: 1.5;
  max-width: 700px;
}

/* Mode Switcher & Actions */
.header-actions-row {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
  padding-top: 4px;
}
.segmented-control {
  display: inline-flex;
  background: var(--bg-sidebar);
  border: 1px solid var(--border);
  border-radius: 6px;
  padding: 2px;
}
.seg-btn {
  font-size: 11px;
  font-weight: 500;
  padding: 5px 12px;
  border-radius: 4px;
  border: none;
  background: transparent;
  color: var(--text-muted);
  cursor: pointer;
  transition: all 0.12s;
}
.seg-btn.active {
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border: 1px solid var(--accent-dim);
  font-weight: 600;
  box-shadow: 0 0 8px var(--accent-soft);
}
.btn-action {
  background: var(--accent-cyan);
  color: #080d14;
  border: none;
  font-size: 12px;
  font-weight: 600;
  padding: 6px 16px;
  border-radius: 6px;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  box-shadow: 0 0 14px var(--accent-glow);
  transition: all 0.15s ease;
}
.btn-action:hover {
  filter: brightness(1.1);
  box-shadow: 0 0 20px var(--accent-glow);
}

button:disabled { opacity:.48; cursor:default; box-shadow:none; }
.track-row:focus-visible { outline:2px solid var(--accent-cyan); outline-offset:-2px; }
#reverbToggle[aria-pressed="true"] { color:var(--accent-cyan); border-color:var(--accent-dim); }
#reverbToggle { font-size:11px; }
#engineBadge { cursor:default; }
.studio-status { color:var(--text-sub); font:11px var(--font-mono); }

.btn-outline {
  background: transparent;
  color: var(--text-main);
  border: 1px solid var(--border);
  font-size: 12px;
  font-weight: 500;
  padding: 5px 12px;
  border-radius: 6px;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  transition: all 0.12s;
}
.btn-outline:hover { background: var(--bg-card-hover); border-color: var(--border-focus); }

/* Classic Hi-Fi Stereo Component Deck */
.stereo-deck {
  background: #111215;
  border: 1px solid rgba(255, 255, 255, 0.12);
  border-radius: 8px;
  padding: 12px 16px 10px 16px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  position: relative;
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.08), 0 4px 18px rgba(0, 0, 0, 0.45);
}
.stereo-deck::before, .stereo-deck::after {
  content: "";
  position: absolute;
  top: 7px;
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: #252830;
  box-shadow: inset 0 1px 1px #000, 0 1px 0 rgba(255, 255, 255, 0.1);
}
.stereo-deck::before { left: 8px; }
.stereo-deck::after { right: 8px; }

.stereo-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-size: 10px;
  color: var(--text-sub);
  font-family: var(--font-mono);
  letter-spacing: 0.5px;
  padding: 0 4px;
}
.stereo-brand-wrap {
  display: flex;
  align-items: center;
  gap: 8px;
}
.stereo-led {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: #38bdf8;
  box-shadow: 0 0 6px #38bdf8;
  display: inline-block;
  transition: all 0.25s ease;
}
.stereo-led.playing {
  animation: analogGlow 1.8s infinite ease-in-out;
}
.stereo-led.loading {
  background: #f59e0b;
  box-shadow: 0 0 6px #f59e0b;
  animation: pulseLed 0.5s infinite alternate;
}
.stereo-led.off {
  background: #333842;
  box-shadow: none;
}
@keyframes analogGlow {
  0%, 100% { opacity: 0.85; filter: drop-shadow(0 0 3px #38bdf8); }
  50% { opacity: 1.0; filter: drop-shadow(0 0 8px #38bdf8); }
}
@keyframes pulseLed {
  0% { opacity: 0.4; }
  100% { opacity: 1.0; }
}
.stereo-modes {
  display: inline-flex;
  gap: 2px;
  background: #090a0c;
  border: 1px solid rgba(255, 255, 255, 0.08);
  border-radius: 4px;
  padding: 2px;
}
.viz-btn {
  font-size: 9.5px;
  font-family: var(--font-mono);
  background: transparent;
  color: var(--text-muted);
  border: 1px solid transparent;
  padding: 3px 8px;
  border-radius: 3px;
  cursor: pointer;
  transition: all 0.15s cubic-bezier(0.16, 1, 0.3, 1);
}
.viz-btn:hover {
  color: var(--text-main);
  transform: translateY(-1px);
}
.viz-btn.active {
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border-color: var(--accent-dim);
  font-weight: 600;
  box-shadow: 0 0 8px var(--accent-soft);
}
.stereo-display-window {
  position: relative;
  width: 100%;
  height: 80px;
  background: #08090b;
  border: 1px solid rgba(255, 255, 255, 0.06);
  border-radius: 4px;
  box-shadow: inset 0 2px 6px rgba(0, 0, 0, 0.7);
  overflow: hidden;
}
.stereo-display-window::after {
  content: "";
  position: absolute;
  top: 0; left: 0; right: 0; bottom: 0;
  pointer-events: none;
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.04) 0%, rgba(255, 255, 255, 0) 40%, rgba(0, 0, 0, 0.22) 100%),
              repeating-linear-gradient(0deg, transparent, transparent 1px, rgba(0, 0, 0, 0.24) 2px, rgba(0, 0, 0, 0.24) 3px);
  border-radius: 4px;
}
.stereo-display-window.mode-flash::before {
  content: "";
  position: absolute;
  top: 0; left: 0; right: 0; bottom: 0;
  background: rgba(56, 189, 248, 0.24);
  pointer-events: none;
  animation: crtModeFlash 0.32s ease-out forwards;
  z-index: 10;
}
@keyframes crtModeFlash {
  0% { opacity: 1; transform: scaleY(0.04); }
  40% { opacity: 0.8; transform: scaleY(1); }
  100% { opacity: 0; transform: scaleY(1); }
}
canvas#visualizer {
  width: 100%;
  height: 100%;
  display: block;
}
.stereo-labels {
  display: flex;
  justify-content: space-between;
  font-size: 8.5px;
  color: #555b68;
  font-family: var(--font-mono);
  padding: 0 6px;
  letter-spacing: 0.2px;
  transition: opacity 0.15s;
}

/* Hi-Fi 10-Band Graphic Equalizer Component */
.eq-deck {
  background: #111215;
  border: 1px solid rgba(255, 255, 255, 0.12);
  border-radius: 8px;
  padding: 12px 16px 12px 16px;
  display: flex;
  flex-direction: column;
  gap: 10px;
  position: relative;
  box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.08), 0 4px 18px rgba(0, 0, 0, 0.45);
}
.eq-deck::before, .eq-deck::after {
  content: "";
  position: absolute;
  top: 7px;
  width: 5px;
  height: 5px;
  border-radius: 50%;
  background: #252830;
  box-shadow: inset 0 1px 1px #000, 0 1px 0 rgba(255, 255, 255, 0.1);
}
.eq-deck::before { left: 8px; }
.eq-deck::after { right: 8px; }

.eq-header {
  display:flex;
  justify-content:space-between;
  align-items:center;
  flex-wrap:wrap;
  gap:8px;
  padding:0 0 8px;
  border-bottom:1px solid var(--border);
}
.eq-brand-wrap { display:flex; flex-direction:column; gap:2px; }
.eq-title { font-size:13px; font-weight:650; color:var(--text-main); }
.eq-subtitle { font:10px var(--font-mono); color:var(--text-muted); }
.eq-actions-wrap { display:flex; align-items:center; flex-wrap:wrap; gap:6px; }
.eq-preset-picker { display:inline-flex; align-items:center; gap:4px; font-size:11px; color:var(--text-muted); }
.eq-preset-picker select { font:inherit; color:var(--text-main); background:var(--bg-card); border:1px solid var(--border); border-radius:4px; }
.eq-toggle-btn {
  background: var(--accent-soft);
  border: 1px solid var(--accent-dim);
  color: var(--accent-cyan);
  padding: 2px 8px;
  border-radius: 3px;
  font-size: 10px;
  font-weight: 700;
  cursor: pointer;
  transition: all 0.15s ease;
}
.eq-toggle-btn.bypass {
  background: rgba(255, 255, 255, 0.05);
  border-color: rgba(255, 255, 255, 0.1);
  color: #64748b;
}
.eq-reset-btn {
  background: transparent;
  border: 1px solid rgba(255, 255, 255, 0.1);
  color: #94a3b8;
  padding: 2px 8px;
  border-radius: 3px;
  font-size: 10px;
  cursor: pointer;
  transition: all 0.15s ease;
}
.eq-reset-btn:hover {
  background: rgba(255, 255, 255, 0.08);
  color: #f1f5f9;
}

/* One shared hardware-style 0 dB line, aligned with every fader's midpoint. */
.eq-rack-scroll { overflow-x:auto; max-width:100%; }
.eq-rack-body {
  --eq-zero:76px;
  position:relative;
  display:grid;
  grid-template-columns:repeat(10,minmax(34px,1fr));
  gap:5px;
  min-width:420px;
  padding:8px 6px 5px 36px;
  background:var(--bg-app);
  border:1px solid var(--border);
  border-radius:5px;
}
.eq-center-guideline {
  position:absolute;
  top:var(--eq-zero);
  left:34px;
  right:6px;
  border-top:1px solid var(--accent-dim);
  pointer-events:none;
  z-index:1;
}
.eq-scale {
  position:absolute; left:6px; text-align:right; width:25px;
  font:9px var(--font-mono); color:var(--text-muted);
  transform:translateY(-50%);
}
.eq-scale-max { top:calc(var(--eq-zero) - 34px); }
.eq-scale-zero { top:var(--eq-zero); color:var(--accent); font-weight:700; }
.eq-scale-min { top:calc(var(--eq-zero) + 34px); }
.eq-band-col:has(input:disabled) { opacity:.4; }
.eq-band-col {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  position: relative;
  z-index: 2;
}
.eq-readout-badge {
  font-family: var(--font-mono);
  font-size: 9px;
  font-weight: 700;
  color: var(--text-muted);
  font-variant-numeric:tabular-nums;
  white-space:nowrap;
  height: 14px;
  line-height: 14px;
  transition: color 0.15s ease;
}
.eq-band-col.boosted .eq-readout-badge {
  color: var(--accent-cyan);
  text-shadow: 0 0 6px var(--accent-glow);
}
.eq-band-col.cut .eq-readout-badge {
  color: #f87171;
}
.eq-fader-slot {
  position: relative;
  width: 26px;
  height: 96px;
  display: flex;
  align-items: center;
  justify-content: center;
}
.eq-track-groove {
  position: absolute;
  top: 4px;
  bottom: 4px;
  width: 4px;
  background: rgba(0, 0, 0, 0.85);
  border: 1px solid rgba(255, 255, 255, 0.08);
  border-radius: 2px;
  box-shadow: inset 0 1px 3px rgba(0, 0, 0, 0.9);
}
.eq-fader-input {
  -webkit-appearance:none;
  appearance:none;
  width:86px;
  height:26px;
  flex:none;
  background:transparent;
  outline:none;
  transform:rotate(-90deg);
  cursor:ns-resize;
  margin:0;
  z-index:3;
}
.eq-fader-input::-webkit-slider-runnable-track { height:2px; background:transparent; }
.eq-fader-input::-webkit-slider-thumb {
  -webkit-appearance:none;
  appearance:none;
  width:18px;
  height:12px;
  opacity:0;
}
.eq-visual-thumb {
  position:absolute;
  width:16px;
  height:10px;
  top:50%;
  left:50%;
  border-radius:3px;
  border:1px solid var(--border-focus);
  background:var(--text-muted);
  pointer-events:none;
  transform:translate(-50%, calc(-50% + var(--eq-thumb-offset, 0px)));
  transition:transform 150ms ease-out;
}
.eq-fader-input:hover + .eq-visual-thumb { background:var(--text-main); }
.eq-fader-input:focus-visible + .eq-visual-thumb { outline:2px solid var(--accent); outline-offset:2px; }
.eq-fader-slot.is-dragging .eq-visual-thumb,
.eq-fader-input:active + .eq-visual-thumb { transition:none; }
@media (prefers-reduced-motion: reduce) { .eq-visual-thumb { transition:none; } }
.eq-freq-label {
  font-family: var(--font-mono);
  font-size: 9px;
  font-weight: 700;
  color: #64748b;
  letter-spacing: 0.2px;
}

/* Responsive Grid Cards */
.cards-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(260px, 100%), 1fr));
  gap: 14px;
}
.card {
  background: var(--bg-card);
  border: 1px solid var(--border);
  border-radius: 8px;
  padding: 14px 16px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  min-width: 0;
  transition: transform 0.2s cubic-bezier(0.16, 1, 0.3, 1),
              border-color 0.2s ease,
              box-shadow 0.2s ease;
}
.card:hover {
  transform: translateY(-2px);
  border-color: rgba(56, 189, 248, 0.25);
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.45), 0 0 12px rgba(56, 189, 248, 0.06);
}
.card-title {
  font-size: 11px;
  font-weight: 600;
  text-transform: uppercase;
  color: var(--text-sub);
  letter-spacing: 0.4px;
  margin-bottom: 2px;
}
.row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 4px 6px;
  margin: 0 -6px;
  border-radius: 4px;
  font-size: 12px;
  border-bottom: 1px solid var(--border-subtle);
  transition: background 0.12s ease;
}
.row:hover {
  background: rgba(255, 255, 255, 0.03);
}
.row:last-child { border-bottom: none; }
.row-label { color: var(--text-muted); }
.row-value {
  font-family: var(--font-mono);
  font-weight: 500;
  color: var(--text-main);
  transition: color 0.3s ease, text-shadow 0.3s ease;
}
.row-value.flash {
  color: var(--accent-cyan);
  text-shadow: 0 0 8px var(--accent-glow);
}

/* Bottom Floating/Docked Player */
footer {
  min-height:44px;
  background:var(--bg-sidebar);
  border-top:1px solid var(--border);
  display:grid;
  grid-template-columns:minmax(0,1fr) minmax(0,380px) max-content;
  grid-template-areas:"title seek actions";
  align-items:center;
  padding:4px 12px;
  flex-shrink:0;
  gap:5px 12px;
}
.player-left {
  grid-area:title;
  display:flex;
  align-items:center;
  gap:7px;
  min-width:0;
}
footer .now-playing-caption { display:none; }
.now-playing-code {
  font-family: var(--font-mono);
  font-size: 11px;
  font-weight: 600;
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border: 1px solid var(--accent-dim);
  padding: 3px 6px;
  border-radius: 4px;
  flex-shrink: 0;
}
.now-playing-info {
  min-width: 0;
}
.now-playing-title {
  font-size: 12px;
  font-weight: 600;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  color: #fff;
}
.now-playing-status {
  font-size: 10.5px;
  color: var(--text-sub);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  margin-top: 1px;
}

/* Timeline is capped at 300px between its timestamps. */
.player-center {
  grid-area:seek;
  justify-self:center;
  width:100%;
  min-width:0;
  max-width:380px;
}
.controls-row {
  display:flex;
  align-items:center;
  padding:2px;
  gap:2px;
  border:1px solid var(--border);
  border-radius:5px;
}
.controls-row .ctrl-btn, .controls-row .play-btn-circle {
  width:26px;
  height:24px;
  border-radius:3px;
}
.ctrl-btn {
  background: transparent;
  border: none;
  color: var(--text-muted);
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: color 0.15s ease, transform 0.15s cubic-bezier(0.16, 1, 0.3, 1);
}
.ctrl-btn:hover {
  color: #fff;
  transform: scale(1.15);
}
.ctrl-btn:active {
  transform: scale(0.92);
}
.play-btn-circle {
  border: none;
  padding: 0;
  width: 30px;
  height: 30px;
  border-radius: 50%;
  background: var(--accent-cyan);
  color: #080d14;
  box-shadow: 0 0 12px var(--accent-glow);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: transform 0.15s cubic-bezier(0.16, 1, 0.3, 1),
              box-shadow 0.2s ease,
              filter 0.15s ease;
}
.play-btn-circle:hover {
  transform: scale(1.1);
  filter: brightness(1.12);
  box-shadow: 0 0 18px var(--accent-glow);
}
.play-btn-circle:active {
  transform: scale(0.92);
}
.play-btn-circle.playing {
  animation: pulsePlayRing 2.2s infinite cubic-bezier(0.4, 0, 0.2, 1);
}
@keyframes pulsePlayRing {
  0% {
    box-shadow: 0 0 12px var(--accent-glow), 0 0 0 0 rgba(56, 189, 248, 0.5);
  }
  60% {
    box-shadow: 0 0 20px var(--accent-glow), 0 0 0 8px rgba(56, 189, 248, 0);
  }
  100% {
    box-shadow: 0 0 12px var(--accent-glow), 0 0 0 0 rgba(56, 189, 248, 0);
  }
}

.scrubber-container {
  display: flex;
  align-items: center;
  gap: 8px;
  width: 100%;
}
.time-text {
  font-family: var(--font-mono);
  font-size: 10px;
  color: var(--text-sub);
  flex: 0 0 32px;
}
.time-text.right { text-align: right; }
.scrubber-wrap {
  position: relative;
  flex: 1;
  min-width:0;
  max-width:300px;
  display:flex;
  align-items:center;
}
.scrubber-loop-region {
  position: absolute;
  top: 50%;
  transform: translateY(-50%);
  height: 5px;
  background: rgba(56, 189, 248, 0.22);
  border-left: 2px solid var(--accent-cyan);
  border-right: 2px solid var(--accent-cyan);
  border-radius: 1px;
  pointer-events: none;
  display: none;
  z-index: 1;
  box-shadow: 0 0 8px rgba(56, 189, 248, 0.3);
}
.slider-bar {
  position: relative;
  z-index: 2;
  flex: 1;
  width:100%;
  min-width:0;
  max-width:300px;
  -webkit-appearance: none;
  height: 4px;
  border-radius: 2px;
  background: linear-gradient(90deg, var(--accent-cyan) 0%, var(--accent-cyan) var(--scrub-pct, 0%), rgba(255, 255, 255, 0.12) var(--scrub-pct, 0%));
  outline: none;
  cursor: pointer;
  transition: background 0.04s linear;
}
.slider-bar:hover {
  filter: brightness(1.15);
}
.slider-bar::-webkit-slider-thumb {
  -webkit-appearance: none;
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: var(--accent-cyan);
  box-shadow: 0 0 8px var(--accent-glow);
  cursor: pointer;
  transition: transform 0.15s cubic-bezier(0.16, 1, 0.3, 1), box-shadow 0.15s ease;
}
.slider-bar:hover::-webkit-slider-thumb {
  transform: scale(1.35);
  box-shadow: 0 0 14px var(--accent-cyan);
}

/* Right action group: transport, then persistent player options. */
.player-right {
  grid-area:actions;
  display:flex;
  align-items:center;
  gap:6px;
  justify-content:flex-end;
}
.chip-toggle {
  background: transparent;
  border: 1px solid var(--border);
  color: var(--text-muted);
  padding: 3px 8px;
  border-radius: 4px;
  font-size: 10.5px;
  font-weight: 500;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 5px;
  transition: all 0.15s cubic-bezier(0.16, 1, 0.3, 1);
}
.chip-toggle:hover {
  color: var(--text-main);
  border-color: var(--border-focus);
  transform: translateY(-1px);
}
.chip-toggle:active {
  transform: scale(0.93);
}
.chip-toggle.active {
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border-color: var(--accent-dim);
  box-shadow: 0 0 8px var(--accent-soft);
}
.chip-toggle.active::before {
  content: "";
  width: 4.5px;
  height: 4.5px;
  border-radius: 50%;
  background: var(--accent-cyan);
  box-shadow: 0 0 6px var(--accent-cyan);
  animation: ledBlink 2.5s infinite ease-in-out;
}
@keyframes ledBlink {
  0%, 100% { opacity: 0.9; }
  50% { opacity: 0.45; }
}
.player-right .icon-toggle { position:relative; width:28px; height:26px; padding:3px; justify-content:center; }
.player-right .icon-toggle svg, .volume-control svg { width:15px; height:15px; flex:none; }
.player-right .icon-toggle.active::before { position:absolute; right:2px; bottom:2px; animation:none; }
.volume-control { position:relative; display:inline-flex; }
.volume-popup {
  display:grid; justify-items:center; gap:4px;
  position:absolute; right:0; bottom:calc(100% + 7px); z-index:90;
  min-width:50px; padding:6px; border:1px solid var(--border-focus);
  border-radius:6px; color:var(--text-main); background:var(--bg-card);
  box-shadow:0 8px 20px rgba(0,0,0,.42);
}
.volume-popup[hidden] { display:none; }
.volume-popup output { font:11px var(--font-mono); white-space:nowrap; }
.volume-popup input {
  writing-mode:vertical-lr; direction:rtl; accent-color:var(--accent);
  width:23px; height:112px; cursor:pointer;
}
.volume-popup input:focus-visible { outline:2px solid var(--accent); outline-offset:1px; }
/* Global Toast Notification Container */
.toast-container {
  position: fixed;
  bottom: 84px;
  right: 24px;
  z-index: 999;
  display: flex;
  flex-direction: column;
  gap: 8px;
  pointer-events: none;
}
.toast-item {
  background: #0d1117;
  border: 1px solid var(--accent-dim);
  border-left: 3px solid var(--accent-cyan);
  border-radius: 6px;
  padding: 8px 14px;
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.6), 0 0 12px var(--accent-soft);
  color: var(--text-main);
  font-size: 11.5px;
  font-family: var(--font-sans);
  display: flex;
  align-items: center;
  gap: 8px;
  animation: toastSlideIn 0.22s cubic-bezier(0.16, 1, 0.3, 1) forwards;
  pointer-events: auto;
}
.toast-item.toast-out {
  animation: toastSlideOut 0.22s cubic-bezier(0.16, 1, 0.3, 1) forwards;
}
@keyframes toastSlideIn {
  from { opacity: 0; transform: translateY(12px) scale(0.96); }
  to { opacity: 1; transform: translateY(0) scale(1); }
}
@keyframes toastSlideOut {
  from { opacity: 1; transform: translateY(0) scale(1); }
  to { opacity: 0; transform: translateY(-8px) scale(0.96); }
}

/* Empty Sidebar State */
.empty-sidebar {
  padding: 36px 18px;
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  gap: 12px;
  color: var(--text-muted);
}
.empty-disc-icon {
  width: 54px;
  height: 54px;
  border-radius: 50%;
  background: rgba(56, 189, 248, 0.08);
  border: 1px dashed rgba(56, 189, 248, 0.35);
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--accent-cyan);
  margin-bottom: 4px;
}
.empty-disc-icon svg {
  width: 28px;
  height: 28px;
  stroke: currentColor;
  fill: none;
  stroke-width: 1.5;
}
.empty-title {
  font-size: 13px;
  font-weight: 700;
  letter-spacing: 0.05em;
  color: #f1f5f9;
  text-transform: uppercase;
}
.empty-subtitle {
  font-size: 11px;
  line-height: 1.5;
  color: #94a3b8;
  max-width: 210px;
}
.empty-action-btn {
  margin-top: 6px;
  background: var(--accent-cyan);
  color: #06090e;
  border: none;
  border-radius: 6px;
  padding: 8px 16px;
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.04em;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  box-shadow: 0 0 16px rgba(56, 189, 248, 0.3);
  transition: all 0.15s ease;
}
.empty-action-btn:hover {
  transform: translateY(-1px);
  box-shadow: 0 0 24px rgba(56, 189, 248, 0.5);
  background: #7dd3fc;
}

/* Modal Backdrop & Container */
.modal-backdrop {
  position: fixed;
  inset: 0;
  background: rgba(4, 7, 12, 0.78);
  backdrop-filter: blur(8px);
  -webkit-backdrop-filter: blur(8px);
  z-index: 10000;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 16px;
  opacity: 0;
  pointer-events: none;
  transition: opacity 0.18s cubic-bezier(0.16, 1, 0.3, 1);
}
.modal-backdrop.active {
  opacity: 1;
  pointer-events: auto;
}
.modal-dialog {
  background: linear-gradient(180deg, #131722 0%, #0c0f16 100%);
  border: 1px solid rgba(56, 189, 248, 0.28);
  box-shadow: 0 24px 64px rgba(0, 0, 0, 0.9), 0 0 32px rgba(56, 189, 248, 0.1);
  border-radius: 12px;
  width: 100%;
  max-width: 580px;
  max-height: 88vh;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 14px;
  padding: 20px 22px;
  transform: scale(0.97) translateY(6px);
  transition: transform 0.18s cubic-bezier(0.16, 1, 0.3, 1);
}
.modal-dialog::-webkit-scrollbar {
  width: 6px;
}
.modal-dialog::-webkit-scrollbar-thumb {
  background: rgba(255, 255, 255, 0.15);
  border-radius: 3px;
}
.modal-backdrop.active .modal-dialog {
  transform: scale(1) translateY(0);
}
.modal-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  border-bottom: 1px solid rgba(255, 255, 255, 0.08);
  padding-bottom: 12px;
}
.modal-title-group {
  display: flex;
  flex-direction: column;
  gap: 3px;
}
.modal-title-row {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--accent-cyan);
}
.modal-title-row svg {
  width: 18px;
  height: 18px;
  stroke: currentColor;
  fill: none;
  stroke-width: 1.5;
}
.modal-title {
  font-size: 15px;
  font-weight: 700;
  color: #f8fafc;
  letter-spacing: -0.01em;
}
.modal-subtitle {
  font-size: 11px;
  color: #94a3b8;
  line-height: 1.4;
}
.modal-close-btn {
  background: transparent;
  border: 1px solid rgba(255, 255, 255, 0.1);
  color: #94a3b8;
  width: 26px;
  height: 26px;
  border-radius: 5px;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  padding: 0;
  transition: all 0.15s ease;
}
.modal-close-btn:hover {
  background: rgba(255, 255, 255, 0.08);
  color: #f8fafc;
  border-color: rgba(255, 255, 255, 0.25);
}
.modal-close-btn svg {
  width: 14px;
  height: 14px;
  fill: currentColor;
}

/* Disc Card / Section */
.disc-card {
  background: rgba(20, 26, 38, 0.65);
  border: 1px solid rgba(255, 255, 255, 0.08);
  border-radius: 8px;
  padding: 12px 14px;
  display: flex;
  flex-direction: column;
  gap: 10px;
  transition: all 0.15s ease;
}
.disc-card.active-source {
  border-color: rgba(56, 189, 248, 0.45);
  background: rgba(14, 30, 48, 0.55);
  box-shadow: 0 0 16px rgba(56, 189, 248, 0.08);
}
.disc-card-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
}
.disc-card-title-wrap {
  display: flex;
  align-items: center;
  gap: 8px;
}
.disc-badge-tag {
  font-size: 10px;
  font-weight: 700;
  letter-spacing: 0.04em;
  padding: 2px 7px;
  border-radius: 4px;
  text-transform: uppercase;
}
.disc-badge-tag.leon {
  background: rgba(56, 189, 248, 0.15);
  color: var(--accent-cyan);
  border: 1px solid rgba(56, 189, 248, 0.3);
}
.disc-badge-tag.claire {
  background: rgba(244, 63, 94, 0.15);
  color: #fb7185;
  border: 1px solid rgba(244, 63, 94, 0.3);
}
.disc-badge-tag.folder {
  background: rgba(148, 163, 184, 0.15);
  color: #cbd5e1;
  border: 1px solid rgba(148, 163, 184, 0.25);
}
.disc-name {
  font-size: 13px;
  font-weight: 700;
  color: #f1f5f9;
}
.disc-status-pill {
  font-size: 9.5px;
  font-weight: 700;
  letter-spacing: 0.04em;
  padding: 2px 6px;
  border-radius: 4px;
  text-transform: uppercase;
}
.disc-status-pill.active {
  background: rgba(56, 189, 248, 0.2);
  color: var(--accent-cyan);
  border: 1px solid rgba(56, 189, 248, 0.45);
}
.disc-status-pill.idle {
  background: rgba(255, 255, 255, 0.05);
  color: #64748b;
  border: 1px solid rgba(255, 255, 255, 0.08);
}

/* File Path & Browse Row */
.file-browse-row {
  display: flex;
  align-items: center;
  gap: 8px;
}
.file-path-input {
  flex: 1;
  min-width: 0;
  background: rgba(9, 13, 20, 0.85);
  border: 1px solid rgba(255, 255, 255, 0.1);
  border-radius: 6px;
  padding: 7px 10px;
  font-family: var(--font-mono);
  font-size: 11px;
  color: #cbd5e1;
  outline: none;
  transition: border-color 0.15s ease;
}
.file-path-input:focus {
  border-color: rgba(56, 189, 248, 0.5);
}
.file-path-input::placeholder {
  color: #475569;
  font-style: italic;
}
.btn-browse {
  background: rgba(255, 255, 255, 0.08);
  border: 1px solid rgba(255, 255, 255, 0.15);
  color: #f1f5f9;
  padding: 6px 12px;
  border-radius: 6px;
  font-size: 11.5px;
  font-weight: 600;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 5px;
  flex-shrink: 0;
  transition: all 0.15s ease;
}
.btn-browse:hover {
  background: rgba(255, 255, 255, 0.15);
  border-color: rgba(255, 255, 255, 0.3);
}
.btn-browse svg {
  width: 12px;
  height: 12px;
  fill: currentColor;
}

/* Checksum Box */
.checksum-box {
  background: rgba(11, 15, 24, 0.7);
  border: 1px solid rgba(255, 255, 255, 0.06);
  border-radius: 6px;
  padding: 8px 10px;
  display: flex;
  flex-direction: column;
  gap: 6px;
  font-size: 10.5px;
}
.checksum-row {
  display: flex;
  align-items: center;
  gap: 8px;
}
.checksum-label {
  font-size: 9.5px;
  font-weight: 700;
  color: #64748b;
  width: 72px;
  flex-shrink: 0;
  text-transform: uppercase;
  letter-spacing: 0.03em;
}
.checksum-value {
  font-family: var(--font-mono);
  font-size: 10.5px;
  color: #94a3b8;
  letter-spacing: 0.03em;
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  user-select: all;
}
.checksum-value.expected {
  color: #38bdf8;
  cursor: pointer;
}
.checksum-value.expected:hover {
  text-decoration: underline;
}
.checksum-badge {
  font-size: 9px;
  font-weight: 700;
  padding: 1px 6px;
  border-radius: 4px;
  letter-spacing: 0.04em;
  text-transform: uppercase;
  flex-shrink: 0;
}
.checksum-badge.match {
  background: rgba(16, 185, 129, 0.18);
  color: #34d399;
  border: 1px solid rgba(16, 185, 129, 0.4);
}
.checksum-badge.mismatch {
  background: rgba(239, 68, 68, 0.18);
  color: #f87171;
  border: 1px solid rgba(239, 68, 68, 0.4);
}
.checksum-badge.unverified {
  background: rgba(148, 163, 184, 0.1);
  color: #94a3b8;
  border: 1px solid rgba(148, 163, 184, 0.2);
}
.icon-copy-btn {
  background: transparent;
  border: none;
  color: #64748b;
  width: 16px;
  height: 16px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  padding: 0;
  border-radius: 3px;
  transition: color 0.15s ease;
  flex-shrink: 0;
}
.icon-copy-btn:hover {
  color: #e2e8f0;
}
.icon-copy-btn svg {
  width: 11px;
  height: 11px;
  fill: currentColor;
}

/* Disc Action Row */
.disc-action-row {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: 8px;
}
.btn-validate {
  background: rgba(56, 189, 248, 0.1);
  border: 1px solid rgba(56, 189, 248, 0.3);
  color: var(--accent-cyan);
  padding: 5px 12px;
  border-radius: 5px;
  font-size: 11px;
  font-weight: 600;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 5px;
  transition: all 0.15s ease;
}
.btn-validate:hover:not(:disabled) {
  background: rgba(56, 189, 248, 0.2);
  border-color: rgba(56, 189, 248, 0.5);
}
.btn-validate:disabled, .btn-load-disc:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}
.btn-validate svg, .btn-load-disc svg {
  width: 11px;
  height: 11px;
  fill: currentColor;
}
.btn-load-disc {
  background: var(--accent-cyan);
  border: none;
  color: #070b12;
  padding: 5px 14px;
  border-radius: 5px;
  font-size: 11px;
  font-weight: 700;
  cursor: pointer;
  display: inline-flex;
  align-items: center;
  gap: 5px;
  box-shadow: 0 0 10px rgba(56, 189, 248, 0.25);
  transition: all 0.15s ease;
}
.btn-load-disc:hover:not(:disabled) {
  background: #7dd3fc;
  box-shadow: 0 0 16px rgba(56, 189, 248, 0.45);
}

/* Inline Progress Bar */
.disc-progress {
  display: flex;
  flex-direction: column;
  gap: 4px;
  background: rgba(56, 189, 248, 0.05);
  border: 1px solid rgba(56, 189, 248, 0.2);
  border-radius: 5px;
  padding: 6px 8px;
}
.disc-progress-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-size: 10px;
}
.disc-progress-text {
  color: #cbd5e1;
  font-weight: 500;
}
.disc-progress-pct {
  font-family: var(--font-mono);
  color: var(--accent-cyan);
  font-weight: 700;
}
.disc-progress-track {
  width: 100%;
  height: 3px;
  background: rgba(255, 255, 255, 0.08);
  border-radius: 2px;
  overflow: hidden;
}
.disc-progress-fill {
  height: 100%;
  background: linear-gradient(90deg, #0284c7, var(--accent-cyan));
  box-shadow: 0 0 6px var(--accent-cyan);
  transition: width 0.12s ease-out;
}

/* Modal Footer Bar */
.modal-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  border-top: 1px solid rgba(255, 255, 255, 0.08);
  padding-top: 12px;
  margin-top: 2px;
}
.modal-active-summary {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 11px;
  color: #94a3b8;
}
.modal-active-summary strong {
  color: #f1f5f9;
}
.modal-active-summary .dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--accent-cyan);
  box-shadow: 0 0 6px var(--accent-cyan);
}
.btn-modal-done {
  background: rgba(255, 255, 255, 0.08);
  border: 1px solid rgba(255, 255, 255, 0.15);
  color: #f1f5f9;
  padding: 6px 18px;
  border-radius: 6px;
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.15s ease;
}
.btn-modal-done:hover {
  background: rgba(255, 255, 255, 0.15);
  border-color: rgba(255, 255, 255, 0.3);
}
/* Canonical source. Skins supply the accent and foreground treatment. */
.cursor-selector-indicator {
  position: absolute;
  z-index: 1;
  top: 0;
  left: 0;
  width: 0;
  height: 0;
  border-radius: var(--selector-radius, 4px);
  background: color-mix(in srgb, var(--selector-accent, var(--accent)) 22%, transparent);
  box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--selector-accent, var(--accent)) 34%, transparent);
  opacity: 0;
  pointer-events: none;
  transform: translate3d(0, 0, 0);
  transition:
    transform var(--selection-animation-duration, 200ms) var(--selection-animation-easing, cubic-bezier(0.2, 0, 0, 1)),
    width var(--selection-animation-duration, 200ms) var(--selection-animation-easing, cubic-bezier(0.2, 0, 0, 1)),
    height var(--selection-animation-duration, 200ms) var(--selection-animation-easing, cubic-bezier(0.2, 0, 0, 1)),
    border-radius var(--selection-animation-duration, 200ms) var(--selection-animation-easing, cubic-bezier(0.2, 0, 0, 1)),
    opacity 100ms linear;
  will-change: transform, width, height;
}
.cursor-selector-indicator.is-ready { opacity: 1; }
.cursor-selector-indicator.is-hidden,
.cursor-selector-indicator.is-clipped { visibility: hidden; }
.cursor-selector-indicator.is-instant { transition: none !important; }

[data-sb-motion="off"] .cursor-selector-indicator { transition-duration: 0ms; }
@media (prefers-reduced-motion: reduce) {
  .cursor-selector-indicator { transition-duration: 0ms; will-change: auto; }
}


html.theme-spc {
  --bg-app:#090b0f; --bg-sidebar:#111419; --bg-card:#141820;
  --bg-card-hover:#202633; --bg-active:#102b3f; --border:#292f39; --border-subtle:#1b2029;
  --border-focus:#67c7ff; --text-main:#e0e1eb; --text-muted:#858aa7; --text-sub:#858aa7;
  --accent:#67c7ff; --accent-cyan:#67c7ff; --accent-glow:rgba(103,199,255,.32);
  --accent-soft:rgba(103,199,255,.14); --accent-dim:rgba(103,199,255,.28); --accent-pill:rgba(103,199,255,.10);
  --font-sans:ui-monospace,SFMono-Regular,Menlo,monospace;
  --selector-accent:#67c7ff; --selector-radius:4px;
}
.theme-spc header, .theme-spc footer, .theme-spc .sidebar { background:var(--bg-sidebar); border-color:var(--border); }
.theme-spc .track-header, .theme-spc .stereo-deck, .theme-spc .eq-deck, .theme-spc .card {
  background:var(--bg-card); border-color:var(--border);
}
.theme-spc .track-list { position:relative; isolation:isolate; }
.theme-spc .track-row { position:relative; z-index:2; border-radius:4px; border-color:transparent; }
.cursor-sliding .track-row:hover,
.cursor-sliding .track-row.selected { background:none; }
.theme-spc:not(.cursor-sliding) .track-row.selected {
  background:var(--bg-active);
  border-color:var(--accent-dim);
}
.theme-spc .track-row.playing { box-shadow:inset 2px 0 var(--selector-accent); }
.theme-spc button:focus-visible, .theme-spc input:focus-visible, .theme-spc .track-row:focus-visible {
  outline:2px solid var(--selector-accent); outline-offset:-2px;
}
.theme-spc .track-num { color:var(--text-muted); }
.cursor-sliding .cursor-selector-indicator { display:block; z-index:40; }
.cursor-sliding .selector-current, .cursor-sliding .selector-current :is(.track-name, .track-num, svg) {
  color:color-mix(in srgb, var(--selector-accent, var(--accent)) 62%, white);
}
.theme-spc .track-row:focus-visible, .theme-spc select:focus-visible {
  outline:2px solid var(--selector-accent); outline-offset:-2px;
}
html:not(.cursor-sliding) .cursor-selector-indicator { display:none; }
.listening header .brand-badge, .listening header .btn-ghost[onclick*="batchExport"],
.listening .sidebar-resizer, .listening .main-content { display:none; }
.listening .sidebar { width:100% !important; max-width:none; min-width:0; border:0; }
.listening .sidebar-search { padding-inline:10px; }
.listening .category-bar { display:none; }
.listening .track-list { padding:0; overflow:auto; }
.playlist-board {
  display:grid;
  grid-auto-flow:column;
  grid-auto-columns:minmax(190px,1fr);
  align-items:stretch;
  gap:6px;
  min-width:100%;
  padding:0 8px 8px;
}
.playlist-single .playlist-board { grid-auto-flow:row; grid-auto-columns:minmax(0, 1fr); }
.playlist-duration {
  display:none; flex:none; margin-left:auto; padding-left:4px;
  font:11px var(--font-mono); font-variant-numeric:tabular-nums; color:var(--text-muted);
}
.playlist-rows .playlist-duration { display:block; }
.playlist-column { min-width:0; background:var(--bg-card); border:1px solid var(--border); border-radius:5px; }
.playlist-heading {
  display:flex; justify-content:space-between; align-items:baseline; gap:4px;
  position:sticky; top:0; z-index:3;
  padding:8px 9px;
  font-size:12px; color:var(--text-main); background:var(--bg-sidebar);
  border-bottom:1px solid var(--border);
}
.playlist-heading small { color:var(--text-muted); font-size:10px; font-weight:400; }
.playlist-rows { padding:4px; }
.playlist-rows .track-row { min-height:34px; padding:4px 5px; gap:5px; }
.playlist-rows .track-name { white-space:normal; overflow-wrap:anywhere; line-height:1.2; }
.playlist-rows .track-info-sub { display:none; }
.listening .track-list:focus-visible, .listening .track-row:focus-visible {
  outline:2px solid var(--accent); outline-offset:-2px;
}
@media(max-width:510px) {
  .playlist-board { grid-auto-columns:minmax(185px,70vw); }
}
@media(prefers-reduced-motion:reduce) {
  .playlist-rows .track-row { animation:none; transition:none; }
}
.appearance-picker { display:inline-flex; align-items:center; gap:.35rem; white-space:nowrap; }
.appearance-picker span { color:var(--text-muted); font-size:11px; }
.appearance-picker select {
  color:var(--text-main); background:var(--bg-card); border:1px solid var(--border);
  border-radius:4px; font:inherit; font-size:11px; height:26px; padding:0 5px;
}
@media(max-width:780px) { header .brand-badge { display:none; } header { padding-inline:10px; } }
/* At narrow sizes, all controls stay reachable without a horizontal window scroll. */
@media(max-width:660px) {
  header { height:auto; min-height:42px; padding:5px 8px; gap:4px; align-items:start; flex-direction:column; }
  header .brand { display:none; }
  header .header-actions { flex-wrap:wrap; max-width:100%; gap:4px 6px; }
  header .appearance-picker { gap:4px; }
  header .appearance-picker select { max-width:120px; }
  header .btn-ghost { padding:3px 5px; }
  .workspace { flex-direction:column; }
  .sidebar { width:100% !important; max-width:none; min-width:0; border:0; }
  .sidebar-resizer { display:none; }
  html:not(.listening) .sidebar { flex:2 1 68%; min-height:78px; }
  html:not(.listening) .main-content { flex:1 1 32%; min-height:42px; border-top:1px solid var(--border); padding:6px 8px; gap:8px; }
  html:not(.listening) .main-content > * { flex-shrink:0; }
  .main-content .track-header, .main-content .card { padding:8px; }
  .main-content .header-top, .main-content .header-actions-row { flex-wrap:wrap; }
  .stereo-deck, .eq-deck { max-width:100%; overflow:auto; }
  .sidebar-search, .listening .sidebar-search { padding:3px 8px; }
  .category-bar, .listening .category-bar { padding:2px 8px; flex-wrap:nowrap; }
  .listening .sidebar { flex:1; min-height:0; }
  .track-list, .listening .track-list { min-height:0; padding:1px 8px; }
  .modal-dialog { padding:8px; gap:7px; }
  .modal-dialog > * { flex-shrink:0; }
  .checksum-value { overflow-wrap:anywhere; min-width:0; }
}
@media(max-width:520px) {
  footer {
    grid-template-columns:minmax(0,1fr) max-content;
    grid-template-areas:"title actions" "seek seek";
    padding:4px 8px 6px;
    column-gap:6px;
  }
  footer .now-playing-status { display:none; }
}
.main-content > * { flex-shrink:0; }
.stereo-header, .stereo-brand-wrap, .eq-header, .eq-actions-wrap, .inspector-toolbar { flex-wrap:wrap; row-gap:6px; }
.track-main-title, .track-notes-text { overflow-wrap:anywhere; }
.track-header { padding:14px 16px; }
@media(max-width:760px) { .main-content { padding:10px; } }
@media(max-width:380px) { footer .now-playing-code { display:none; } }
#subStudy[aria-pressed="true"] { color:var(--accent-cyan); background:var(--accent-soft); border-color:var(--accent-dim); }
.sub-study .category-bar, .sub-study #batchExport { display:none; }
.sub-study .track-notes-text { color:var(--accent-cyan); font:11px/1.6 var(--font-mono); }
.sub-study .track-info-sub { color:var(--text-muted); }
.sub-study .now-playing-code { padding-inline:3px; }
#studyFinding { line-height:1.5; }
#relatedCue { margin-left:6px; color:var(--accent-cyan); }
#relatedCue[hidden] { display:none; }
.empty-search { padding:16px; color:#a0abc1; }
#roomMode[aria-pressed=true] {color:var(--accent-cyan);background:var(--accent-soft)}
#roomPanel[hidden] {display:none}
#roomPanel {font-size:12px; min-width:0; container-type:inline-size}
#roomPanel:not([hidden]) {display:grid;gap:9px}
.mixBar,.mixHead {display:flex;align-items:center;gap:8px;flex-wrap:wrap}
.mixBar label {display:grid;gap:4px;font-size:11px;color:var(--text-muted);flex:1;min-width:min(130px,100%)}
.mixBar label:first-child {flex:2;min-width:min(190px,100%)}
.mixBar select {width:100%;min-width:0;background:var(--bg-card);color:var(--text-main);border:1px solid var(--border-focus);border-radius:5px;padding:4px;font-size:12px}
.mixHead {padding:7px 8px;background:var(--bg-active);font-weight:600}
.mixHead button {margin-left:auto}
.mixHint {font-size:11px;color:var(--text-muted);line-height:1.45;font-weight:400}
.mixWarning {color:var(--accent-cyan);font-size:11px}
.mixGroup {border:1px solid var(--border);border-radius:7px;overflow:hidden}
.mixLine {display:grid;grid-template-columns:36px minmax(0,1.25fr) minmax(0,1fr) 44px;gap:10px;align-items:center;padding:4px 8px;min-height:29px}
.mixLine+.mixLine {border-top:1px solid var(--border-subtle)}
.mixLine label {display:flex;align-items:center;gap:7px;font-size:11px;color:var(--text-muted)}
.mixLine output {font:11px var(--font-mono);min-width:23px;text-align:right;color:var(--accent-cyan)}
#roomPanel input {accent-color:var(--accent-cyan);cursor:pointer}
.mixLine input[type=range] {flex:1;min-width:0;width:100%;height:15px}
.mixLine button {padding:2px 5px}
@container(max-width:380px) {
  .mixLine {grid-template-columns:30px minmax(0,1fr) 40px;gap:4px}
  .mixLine label:nth-child(3) {grid-column:2;grid-row:2}
}
.listening:not(.room-view) #roomMode {display:none}
@media(max-width:880px) {header .brand-badge {display:none}}
</style>
</head>
<body>
<span id="listeningCursor" aria-hidden="true" class="cursor-selector-indicator"></span>

<header>
  <div class="brand">
    <span class="brand-name">RE2PLAY</span>
    <span class="brand-badge" id="engineBadge">BGM SYNTHESIS</span>
  </div>
  <div class="header-actions"><div hidden><label class="appearance-picker"><span>Theme</span><select id="themeChoice"><option value="original">Original</option><option value="spc">SPC Boy</option></select></label>
    <label class="appearance-picker"><span>Layout</span><select id="layoutChoice"><option value="full">Full Studio</option><option value="playlist">Playlist Mode</option></select></label></div>
    <button class="btn-ghost" onclick="openSourceModal()">
      <svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M10 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"/></svg>
      Audio Source
    </button>
    <button class="btn-ghost" id="roomMode" aria-pressed="false" title="Switch to PS1 room mixes. Stops playback." onclick="send('setRooms',{enabled:this.getAttribute('aria-pressed')!=='true'})">Room Mixer</button>
    <button class="btn-ghost" id="subStudy" aria-pressed="false" title="Switch to individual SUB sequences and candidate recordings. Stops playback." onclick="send('setStudy', {enabled: this.getAttribute('aria-pressed') !== 'true'})">SUB Study</button>
    <button class="btn-ghost" id="batchExport" onclick="send('batchExport')" title="One pass per cue with flat EQ. Existing files are skipped.">
      <svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M19 9h-4V3H9v6H5l7 7 7-7zM5 18v2h14v-2H5z"/></svg>
      Batch Export FLAC
    </button>
  </div>
</header>

<div class="workspace">
  <!-- Left Navigator -->
  <aside class="sidebar">
    <div class="sidebar-search">
      <div class="search-input-wrap">
        <svg viewBox="0 0 24 24"><path d="M15.5 14h-.79l-.28-.27C15.41 12.59 16 11.11 16 9.5 16 5.91 13.09 3 9.5 3S3 5.91 3 9.5 5.91 16 9.5 16c1.61 0 3.09-.59 4.23-1.57l.27.28v.79l5 4.99L20.49 19l-4.99-5zm-6 0C7.01 14 5 11.99 5 9.5S7.01 5 9.5 5 14 7.01 14 9.5 11.99 14 9.5 14z"/></svg>
        <input type="text" id="searchInput" class="search-input" placeholder="Search track or file…">
      </div>
    </div>
    <div class="category-bar" role="group" aria-label="Resident Evil 2 playlist sections">
      <button class="cat-btn active" aria-pressed="true" onclick="setCategory('all', this)">All</button>
      <button class="cat-btn" aria-pressed="false" onclick="setCategory('main', this)">Main Story</button>
      <button class="cat-btn" aria-pressed="false" onclick="setCategory('sub', this)">Cutscenes</button>
      <button class="cat-btn" aria-pressed="false" onclick="setCategory('rpd', this)">R.P.D.</button>
      <button class="cat-btn" aria-pressed="false" onclick="setCategory('sewers', this)">Sewers</button>
      <button class="cat-btn" aria-pressed="false" onclick="setCategory('lab', this)">Lab</button>
    </div>
    <div class="track-list" id="trackList"></div>
  </aside>
  <div class="sidebar-resizer" id="sidebarResizer"></div>

  <!-- Right Studio Space -->
  <main class="main-content">
    <div class="track-header">
      <div class="header-top">
        <div class="title-area">
          <div class="inspector-toolbar">
            <span class="inspector-caption">Track Inspector</span>
            <span class="track-badge-tag" id="trackTypeTag">No selection</span>
            <button type="button" id="inspectPlaying" class="inspect-playing" onclick="inspectPlayingTrack()" hidden>Inspect Now Playing</button>
          </div>
          <h1 class="track-main-title" id="trackTitle">Choose a cue</h1>
          <div class="track-location-meta" id="trackLocMeta">
            <span id="trackLoc">—</span>
            <span>•</span>
            <span id="trackDuration">—</span>
            <span>•</span>
            <span id="trackBpm">—</span>
          </div>
        </div>
      </div>
      <p class="track-notes-text" id="trackNotes"></p>
      <div id="studyFinding" class="studio-status" hidden>
        <span id="findingText"></span>
        <button type="button" class="btn-ghost" id="relatedCue" onclick="inspectRelated()" hidden></button>
      </div>
      <div id="bankWarning" class="studio-status" role="status" hidden></div>
      <div class="header-actions-row">
        <button class="btn-action" id="inspectPlay" disabled onclick="togglePlaySelected()">
          <svg id="playBtnIcon" width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg>
          <span id="playBtnText">Play inspected track</span>
        </button>
        <div class="segmented-control">
          <button class="seg-btn active" id="btnModeBgm" onclick="setMode('bgm')">BGM synth</button>
          <button class="seg-btn" id="btnModeSap" onclick="setMode('sap')">SAP recording</button>
        </div>
        <button class="btn-outline" id="reverbToggle" onclick="toggleReverb()" title="BGM reverb for playback and export (R)">Reverb</button>
        <button class="btn-outline" id="exportButton" disabled onclick="exportCurrent()" title="Export inspected cue with flat EQ and current BGM reverb (E)">
          <svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M19 9h-4V3H9v6H5l7 7 7-7zM5 18v2h14v-2H5z"/></svg>
          Export FLAC
        </button>
        <span id="sapHint" class="studio-status" hidden>No recording for this cue. Select BGM.</span>
      </div>

      <div role="status" class="studio-status" id="prepareStatus" hidden></div>
    </div>

    <section id="roomPanel" class="card" aria-label="Room mixer" hidden></section>
    <!-- Classic Hi-Fi Stereo Component Deck -->
    <div class="stereo-deck">
      <div class="stereo-header">
        <div class="stereo-brand-wrap">
          <span class="stereo-led off" id="stereoLed"></span>
          <span>ANALYZER</span>
          <div class="stereo-modes">
            <button class="viz-btn active" id="vizBtnEq" onclick="setVizMode('eq')">Spectrum</button>
            <button class="viz-btn" id="vizBtnOsc" onclick="setVizMode('osc')">Oscilloscope</button>
            <button class="viz-btn" id="vizBtnWf" onclick="setVizMode('waterfall')">Waterfall</button>
          </div>
        </div>
        <span id="pipelineLabel">44.1 kHz • SPU ADPCM Synthesis</span>
      </div>
      <div class="stereo-display-window">
        <canvas id="visualizer"></canvas>
      </div>
      <div class="stereo-labels" id="stereoLabels">
        <span>31.5</span>
        <span>63</span>
        <span>125</span>
        <span>250</span>
        <span>500</span>
        <span>1k</span>
        <span>2k</span>
        <span>4k</span>
        <span>8k</span>
        <span>16k</span>
      </div>
    </div>

    <!-- Hi-Fi 10-Band Graphic Equalizer Component -->
    <div class="eq-deck" id="eqDeck">
      <div class="eq-header">
        <div class="eq-brand-wrap">
          <span class="eq-title">Equalizer</span>
          <span class="eq-subtitle">Bass to treble · 10 bands</span>
        </div>
        <div class="eq-actions-wrap">
          <button class="eq-toggle-btn" id="eqBypassBtn" onclick="toggleEqBypass()" aria-label="Equalizer" aria-pressed="true">EQ On</button>
          <label class="eq-preset-picker">Preset
            <select id="eqPresetChoice" onchange="applyEqPreset(this.value)">
              <option value="flat">Flat</option><option value="bass">Bass boost</option>
              <option value="treble">Treble boost</option><option value="rpd">RPD Gothic</option>
              <option value="vocal">Vocal</option><option value="electronic">Club</option>
              <option value="custom" disabled>Custom</option>
            </select>
          </label>
          <button class="eq-reset-btn" onclick="resetEq()">Reset to Flat</button>
        </div>
      </div>
      <div class="eq-rack-scroll">
      <div class="eq-rack-body">
        <div class="eq-center-guideline" aria-hidden="true"></div>
        <span class="eq-scale eq-scale-max" aria-hidden="true">+12</span>
        <span class="eq-scale eq-scale-zero" aria-hidden="true">0 dB</span>
        <span class="eq-scale eq-scale-min" aria-hidden="true">−12</span>
        <!-- 10 Frequency Faders -->
        <div class="eq-band-col" id="eqCol_0">
          <span class="eq-readout-badge" id="eqVal_0">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_0" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(0, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">31.5</span>
        </div>
        <div class="eq-band-col" id="eqCol_1">
          <span class="eq-readout-badge" id="eqVal_1">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_1" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(1, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">63</span>
        </div>
        <div class="eq-band-col" id="eqCol_2">
          <span class="eq-readout-badge" id="eqVal_2">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_2" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(2, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">125</span>
        </div>
        <div class="eq-band-col" id="eqCol_3">
          <span class="eq-readout-badge" id="eqVal_3">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_3" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(3, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">250</span>
        </div>
        <div class="eq-band-col" id="eqCol_4">
          <span class="eq-readout-badge" id="eqVal_4">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_4" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(4, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">500</span>
        </div>
        <div class="eq-band-col" id="eqCol_5">
          <span class="eq-readout-badge" id="eqVal_5">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_5" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(5, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">1k</span>
        </div>
        <div class="eq-band-col" id="eqCol_6">
          <span class="eq-readout-badge" id="eqVal_6">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_6" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(6, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">2k</span>
        </div>
        <div class="eq-band-col" id="eqCol_7">
          <span class="eq-readout-badge" id="eqVal_7">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_7" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(7, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">4k</span>
        </div>
        <div class="eq-band-col" id="eqCol_8">
          <span class="eq-readout-badge" id="eqVal_8">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_8" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(8, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">8k</span>
        </div>
        <div class="eq-band-col" id="eqCol_9">
          <span class="eq-readout-badge" id="eqVal_9">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_9" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(9, this.value)">
            <span class="eq-visual-thumb" aria-hidden="true"></span>
          </div>
          <span class="eq-freq-label">16k</span>
        </div>
      </div>
      </div>
    </div>

    <!-- Neat Attribute Grid -->
    <div class="cards-grid">
      <div class="card">
        <div class="card-title">Playback settings</div>
        <div class="row"><span class="row-label">Pipeline</span><span class="row-value" id="cardPipeline">SPU Sequence Synthesis</span></div>
        <div class="row"><span class="row-label">Output Format</span><span class="row-value" id="cardFormat">44.1 kHz • 16-Bit Stereo</span></div>
        <div class="row"><span class="row-label">Tuning</span><span class="row-value" id="cardTuning">No global offset</span></div>
        <div class="row"><span class="row-label">Reverb</span><span class="row-value" id="cardReverb">Schroeder Stereo Matrix</span></div>
        <div class="row"><span class="row-label">Hardware parity</span><span class="row-value">Not verified</span></div>
      </div>

      <div class="card">
        <div class="card-title">Musical structure · BGM</div>
        <div class="row"><span class="row-label">Sequence</span><span id="cardSequence" class="row-value">—</span></div>
        <div class="row"><span class="row-label">Tempo</span><span class="row-value" id="cardBpm">—</span></div>
        <div class="row"><span class="row-label">Resolution</span><span class="row-value" id="cardRes">—</span></div>
        <div class="row"><span class="row-label">Time Signature</span><span class="row-value" id="cardTimeSig">—</span></div>
        <div class="row"><span class="row-label">Loop Range</span><span class="row-value" id="cardLoop">—</span></div>
        <div class="row"><span class="row-label">MIDI Events</span><span class="row-value" id="cardEvents">—</span></div>
      </div>

      <div class="card">
        <div class="card-title">Bank source</div>
        <div class="row"><span class="row-label">Format</span><span class="row-value" id="cardContainer">—</span></div>
        <div class="row"><span class="row-label">VAB Header (VH)</span><span class="row-value" id="cardVh">—</span></div>
        <div class="row"><span class="row-label">VAB Body (VB)</span><span class="row-value" id="cardVb">—</span></div>
        <div class="row"><span class="row-label">Sample Bank</span><span class="row-value" id="cardVab">—</span></div>
        <div class="row"><span class="row-label">Sample Data</span><span class="row-value" id="cardSampleSize">—</span></div>
      </div>
    </div>
  </main>
</div>

<!-- Bottom Player Bar -->
<footer>
  <div class="player-left">
    <div class="now-playing-code" id="nowCode">--</div>
    <div class="now-playing-info">
      <div class="now-playing-caption">Now Playing</div>
      <div class="now-playing-title" id="nowTitle" aria-live="polite">No track</div>
      <div class="now-playing-status" id="nowStatus">Ready</div>
    </div>
  </div>

  <div class="player-center">
    <div class="scrubber-container">
      <span class="time-text" id="timeCurrent">0:00</span>
      <div class="scrubber-wrap">
        <div class="scrubber-loop-region" id="scrubberLoopRegion"></div>
        <input type="range" disabled class="slider-bar" id="scrubber" aria-label="Seek position" min="0" max="100" step="any" value="0"
               oninput="onScrubInput(this.value)" onchange="onScrubCommit(this.value)">
      </div>
      <span class="time-text right" id="timeDuration">0:00</span>
    </div>
  </div>

  <div class="player-right">
    <div class="controls-row" role="group" aria-label="Playback">
      <button type="button" class="ctrl-btn" onclick="send('playPrev')" title="Previous Track (Cmd+Left)">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor"><path d="M6 6h2v12H6zm3.5 6l8.5 6V6z"/></svg>
      </button>
      <button type="button" class="play-btn-circle" onclick="toggleTransport()" title="Play / Pause (Space)" aria-label="Play now-playing track">
        <svg id="circlePlayIcon" width="13" height="13" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg>
      </button>
      <button type="button" class="ctrl-btn" disabled id="stopButton" onclick="send('stopPlayback')" title="Stop" aria-label="Stop">
        <svg width="12" height="12" viewBox="0 0 12 12" fill="currentColor"><rect x="2" y="2" width="8" height="8" rx="1"/></svg>
      </button>
      <button type="button" class="ctrl-btn" onclick="send('playNext')" title="Next Track (Cmd+Right)">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor"><path d="M6 18l8.5-6L6 6v12zM16 6v12h2V6h-2z"/></svg>
      </button>
    </div>
    <button class="chip-toggle icon-toggle" id="btnLoop" onclick="toggleLoop()" title="Toggle Loop (L)" aria-label="Loop" aria-pressed="true">
      <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="m17 2 4 4-4 4M3 11V9a3 3 0 0 1 3-3h15M7 22l-4-4 4-4m14-1v2a3 3 0 0 1-3 3H3"/></svg>
    </button>
    <div class="volume-control">
      <button type="button" class="chip-toggle icon-toggle" id="volumeButton" aria-label="Volume"
              aria-expanded="false" aria-controls="volumePopup" title="Volume">
        <svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M11 5 6 9H3v6h3l5 4V5Zm4 4a4 4 0 0 1 0 6m3-9a8 8 0 0 1 0 12"/></svg>
      </button>
      <div id="volumePopup" class="volume-popup" role="group" aria-label="Output volume" hidden>
        <output id="volumeLevel" for="volumeSlider">80%</output>
        <input type="range" min="0" max="100" step="5" value="80"
               id="volumeSlider" aria-label="Volume" aria-orientation="vertical" aria-valuetext="80%">
      </div>
    </div>
  </div>
</footer>

<!-- AUDIO SOURCE SELECTOR MODAL -->
<div class="modal-backdrop" id="sourceModal" role="dialog" aria-modal="true" aria-label="Audio source" onclick="handleModalBackdropClick(event)">
  <div class="modal-dialog">
    <div class="modal-header">
      <div class="modal-title-group">
        <div class="modal-title-row">
          <svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="3"/><circle cx="12" cy="12" r="6" stroke-dasharray="2 2"/></svg>
          <span class="modal-title">Audio Source / CD Images</span>
        </div>
        <div class="modal-subtitle">Select Disc 1 or Disc 2 image (.bin / .iso / .cue) or pre-extracted audio directory.</div>
      </div>
      <button class="modal-close-btn" onclick="closeSourceModal()" title="Close (Esc)">
        <svg viewBox="0 0 24 24"><path d="M19 6.41L17.59 5 12 10.59 6.41 5 5 6.41 10.59 12 5 17.59 6.41 19 12 13.41 17.59 19 19 17.59 13.41 12z"/></svg>
      </button>
    </div>

    <!-- DISC 1: LEON KENNEDY -->
    <div class="disc-card" id="cardDisc1">
      <div class="disc-card-header">
        <div class="disc-card-title-wrap">
          <span class="disc-badge-tag leon">Disc 1</span>
          <span class="disc-name">Leon Kennedy</span>
        </div>
        <span class="disc-status-pill idle" id="disc1StatusPill">Unmounted</span>
      </div>

      <div class="file-browse-row">
        <input type="text" class="file-path-input" id="disc1PathInput" readonly placeholder="No file selected — browse for RES2 LEON.bin / .cue…" />
        <button class="btn-browse" onclick="browseDiscFile(1)" title="Browse for Disc 1">
          <svg viewBox="0 0 24 24"><path d="M10 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"/></svg>
          Browse…
        </button>
      </div>

      <div class="checksum-box">
        <div class="checksum-row">
          <span class="checksum-label">Expected:</span>
          <code class="checksum-value expected" title="Expected Redump MD5 (Click to copy)" onclick="copyHash('24c61858810833fe6a8de54effa0fd9a')">24c61858810833fe6a8de54effa0fd9a</code>
          <button class="icon-copy-btn" onclick="copyHash('24c61858810833fe6a8de54effa0fd9a')" title="Copy MD5">
            <svg viewBox="0 0 24 24"><path d="M16 1H4c-1.1 0-2 .9-2 2v14h2V3h12V1zm3 4H8c-1.1 0-2 .9-2 2v14c0 1.1.9 2 2 2h11c1.1 0 2-.9 2-2V7c0-1.1-.9-2-2-2zm0 16H8V7h11v14z"/></svg>
          </button>
        </div>
        <div class="checksum-row">
          <span class="checksum-label">Computed:</span>
          <code class="checksum-value" id="disc1CalcMD5">Not validated yet</code>
          <span class="checksum-badge unverified" id="disc1MatchBadge">Unverified</span>
        </div>
      </div>

      <div class="disc-progress" id="disc1Progress" style="display: none;">
        <div class="disc-progress-header">
          <span class="disc-progress-text" id="disc1ProgressText">Calculating checksum…</span>
          <span class="disc-progress-pct" id="disc1ProgressPct">0%</span>
        </div>
        <div class="disc-progress-track">
          <div class="disc-progress-fill" id="disc1ProgressFill" style="width: 0%;"></div>
        </div>
      </div>

      <div class="disc-action-row">
        <button class="btn-validate" id="disc1ValidateBtn" onclick="validateChecksum(1)">
          <svg viewBox="0 0 24 24"><path d="M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z"/></svg>
          Validate Checksum
        </button>
        <button class="btn-load-disc" id="disc1LoadBtn" onclick="loadDisc(1)">
          <svg viewBox="0 0 24 24"><path d="M8 5v14l11-7z"/></svg>
          Load Disc 1
        </button>
      </div>
    </div>

    <!-- DISC 2: CLAIRE REDFIELD -->
    <div class="disc-card" id="cardDisc2">
      <div class="disc-card-header">
        <div class="disc-card-title-wrap">
          <span class="disc-badge-tag claire">Disc 2</span>
          <span class="disc-name">Claire Redfield</span>
        </div>
        <span class="disc-status-pill idle" id="disc2StatusPill">Unmounted</span>
      </div>

      <div class="file-browse-row">
        <input type="text" class="file-path-input" id="disc2PathInput" readonly placeholder="No file selected — browse for RES2 CLAIRE.bin / .cue…" />
        <button class="btn-browse" onclick="browseDiscFile(2)" title="Browse for Disc 2">
          <svg viewBox="0 0 24 24"><path d="M10 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"/></svg>
          Browse…
        </button>
      </div>

      <div class="checksum-box">
        <div class="checksum-row">
          <span class="checksum-label">Expected:</span>
          <code class="checksum-value expected" title="Expected Redump MD5 (Click to copy)" onclick="copyHash('5cc0402f324fdc4bf432cd5d35b7f46a')">5cc0402f324fdc4bf432cd5d35b7f46a</code>
          <button class="icon-copy-btn" onclick="copyHash('5cc0402f324fdc4bf432cd5d35b7f46a')" title="Copy MD5">
            <svg viewBox="0 0 24 24"><path d="M16 1H4c-1.1 0-2 .9-2 2v14h2V3h12V1zm3 4H8c-1.1 0-2 .9-2 2v14c0 1.1.9 2 2 2h11c1.1 0 2-.9 2-2V7c0-1.1-.9-2-2-2zm0 16H8V7h11v14z"/></svg>
          </button>
        </div>
        <div class="checksum-row">
          <span class="checksum-label">Computed:</span>
          <code class="checksum-value" id="disc2CalcMD5">Not validated yet</code>
          <span class="checksum-badge unverified" id="disc2MatchBadge">Unverified</span>
        </div>
      </div>

      <div class="disc-progress" id="disc2Progress" style="display: none;">
        <div class="disc-progress-header">
          <span class="disc-progress-text" id="disc2ProgressText">Calculating checksum…</span>
          <span class="disc-progress-pct" id="disc2ProgressPct">0%</span>
        </div>
        <div class="disc-progress-track">
          <div class="disc-progress-fill" id="disc2ProgressFill" style="width: 0%;"></div>
        </div>
      </div>

      <div class="disc-action-row">
        <button class="btn-validate" id="disc2ValidateBtn" onclick="validateChecksum(2)">
          <svg viewBox="0 0 24 24"><path d="M9 16.17L4.83 12l-1.42 1.41L9 19 21 7l-1.41-1.41z"/></svg>
          Validate Checksum
        </button>
        <button class="btn-load-disc" id="disc2LoadBtn" onclick="loadDisc(2)">
          <svg viewBox="0 0 24 24"><path d="M8 5v14l11-7z"/></svg>
          Load Disc 2
        </button>
      </div>
    </div>

    <!-- PRE-EXTRACTED AUDIO FOLDER (OPTIONAL) -->
    <div class="disc-card" id="cardFolder">
      <div class="disc-card-header">
        <div class="disc-card-title-wrap">
          <span class="disc-badge-tag folder">Folder</span>
          <span class="disc-name">Pre-extracted Audio Directory</span>
        </div>
        <span class="disc-status-pill idle" id="folderStatusPill">Unmounted</span>
      </div>

      <div class="file-browse-row">
        <input type="text" class="file-path-input" id="folderPathInput" readonly placeholder="Select directory with .BGM and .SAP files…" />
        <button class="btn-browse" onclick="browseFolderDirectory()" title="Browse Directory">
          <svg viewBox="0 0 24 24"><path d="M10 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"/></svg>
          Browse…
        </button>
      </div>

      <div class="disc-action-row">
        <button class="btn-load-disc" id="folderLoadBtn" onclick="loadFolderDirectory()">
          <svg viewBox="0 0 24 24"><path d="M8 5v14l11-7z"/></svg>
          Load Folder
        </button>
      </div>
    </div>

    <!-- MODAL FOOTER -->
    <div class="modal-footer">
      <div class="modal-active-summary">
        <div class="dot"></div>
        <span>Active Source: <strong id="modalActiveName">None</strong> (<span id="modalActiveTrackCount">0 tracks</span>)</span>
      </div>
      <button class="btn-modal-done" onclick="closeSourceModal()">Done</button>
    </div>
  </div>
</div>

<script>
/* VGMMan cursor motion with RE2PLAY-specific clickable targets. */
(() => {
  const targetSelector = [
    "button:not(:disabled)", "input:not([type='hidden']):not(:disabled)",
    "select:not(:disabled)", "textarea:not(:disabled)", "a[href]",
    // A keyboard-focusable region (e.g. the Playlist scrollport) is not an action.
    ".track-row[role='button']", ".checksum-value[onclick]"
  ].join(", ");
  const clippingOverflow = new Set(["auto", "scroll", "hidden", "clip"]);

  function targetFrom(node) {
    return node instanceof Element ? node.closest(targetSelector) : null;
  }

  function clippedBounds(scope, target, bounds) {
    const root = scope.getBoundingClientRect();
    const clip = { left: root.left, top: root.top, right: root.right, bottom: root.bottom };
    for (let ancestor = target.parentElement; ancestor && ancestor !== scope; ancestor = ancestor.parentElement) {
      const style = getComputedStyle(ancestor);
      const rect = ancestor.getBoundingClientRect();
      if (clippingOverflow.has(style.overflowX)) {
        clip.left = Math.max(clip.left, rect.left);
        clip.right = Math.min(clip.right, rect.right);
      }
      if (clippingOverflow.has(style.overflowY)) {
        clip.top = Math.max(clip.top, rect.top);
        clip.bottom = Math.min(clip.bottom, rect.bottom);
      }
    }
    const left = Math.max(bounds.left, clip.left);
    const top = Math.max(bounds.top, clip.top);
    const right = Math.min(bounds.right, clip.right);
    const bottom = Math.min(bounds.bottom, clip.bottom);
    if (right <= left || bottom <= top) return null;
    return {
      x: left - root.left + scope.scrollLeft,
      y: top - root.top + scope.scrollTop,
      width: right - left,
      height: bottom - top
    };
  }

  function attach({
    presentation,
    fallbacks,
    targetClass = "selector-current",
    resizeHandle,
    selectOnClick = false
  }) {
    let selected = null;
    let hovered = null;
    let paintedTarget = null;
    let paintedIndicator = null;
    let observedSize = null;
    let pendingFrame = 0;
    let pendingInstant = false;
    let instantFrame = 0;

    function isAvailable(target, scope = presentation().scope) {
      return target instanceof HTMLElement && scope?.contains(target)
        && target.matches(targetSelector) && !target.disabled
        && target.getAttribute("aria-disabled") !== "true"
        && !target.closest("[hidden], [inert], .is-hidden")
        && getComputedStyle(target).visibility !== "hidden"
        && target.getClientRects().length > 0;
    }

    function activeTarget(scope) {
      return [hovered, selected].find(target => isAvailable(target, scope))
        ?? fallbacks().find(target => isAvailable(target, scope)) ?? null;
    }

    function clearPaintedTarget() {
      paintedTarget?.classList.remove(targetClass);
      resizeObserver?.disconnect();
      paintedTarget = null;
      observedSize = null;
    }

    function hide(indicator, clipped = false) {
      indicator?.classList.toggle("is-hidden", !clipped);
      indicator?.classList.toggle("is-clipped", clipped);
      indicator?.classList.remove("is-ready");
    }

    function finishInstant() {
      if (instantFrame) window.cancelAnimationFrame(instantFrame);
      instantFrame = 0;
      paintedIndicator?.classList.remove("is-instant");
    }

    function paint(instant) {
      const { scope, indicator } = presentation();
      if (indicator !== paintedIndicator) {
        finishInstant();
        hide(paintedIndicator);
        clearPaintedTarget();
        if (!isAvailable(hovered, scope)) hovered = null;
        paintedIndicator = indicator;
      }
      if (!scope || !indicator) return;
      const target = activeTarget(scope);
      if (!target) {
        hide(indicator);
        clearPaintedTarget();
        return;
      }
      const raw = target.getBoundingClientRect();
      let bounds = raw;
      let radius = getComputedStyle(target).borderRadius;
      if (resizeHandle && target.matches(resizeHandle)) {
        const width = Math.max(3, raw.width);
        const height = Math.min(40, raw.height);
        const left = raw.left + (raw.width - width) / 2;
        const top = raw.top + (raw.height - height) / 2;
        bounds = { left, top, right: left + width, bottom: top + height };
        radius = "999px";
      }
      const visible = clippedBounds(scope, target, bounds);
      if (!visible) {
        hide(indicator, true);
        clearPaintedTarget();
        return;
      }

      const styles = {
        width: `${visible.width}px`,
        height: `${visible.height}px`,
        borderRadius: radius,
        transform: `translate3d(${visible.x}px, ${visible.y}px, 0)`
      };
      const first = !indicator.classList.contains("is-ready");
      const changedTarget = target !== paintedTarget;
      const changes = Object.entries(styles).filter(([name, value]) => indicator.style[name] !== value);
      if (!first && !changedTarget && !changes.length) return;
      finishInstant();
      if (first || instant) {
        indicator.classList.add("is-instant");
        instantFrame = window.requestAnimationFrame(finishInstant);
      }
      for (const [name, value] of changes) indicator.style[name] = value;
      indicator.classList.remove("is-hidden", "is-clipped");
      indicator.classList.add("is-ready");

      if (changedTarget) {
        clearPaintedTarget();
        paintedTarget = target;
        target.classList.add(targetClass);
        resizeObserver?.observe(target);
      }
    }

    function update({ instant = false } = {}) {
      pendingInstant ||= instant;
      if (pendingFrame) return;
      pendingFrame = window.requestAnimationFrame(() => {
        pendingFrame = 0;
        const snap = pendingInstant;
        pendingInstant = false;
        paint(snap);
      });
    }

    const resizeObserver = typeof ResizeObserver === "function"
      ? new ResizeObserver(entries => {
        const entry = entries.find(item => item.target === paintedTarget);
        if (!entry) return;
        const size = `${entry.contentRect.width}:${entry.contentRect.height}`;
        if (observedSize !== null && observedSize !== size) update({ instant: true });
        observedSize = size;
      })
      : null;

    function select(target, { keepHover = false, instant = false } = {}) {
      if (target !== null && !isAvailable(target)) return false;
      if (!keepHover) hovered = null;
      selected = target;
      update({ instant });
      return true;
    }

    document.addEventListener("pointerover", event => {
      const target = targetFrom(event.target);
      if (!isAvailable(target) || target === targetFrom(event.relatedTarget)) return;
      hovered = target;
      update();
    });
    document.addEventListener("pointerout", event => {
      const target = targetFrom(event.target);
      const next = targetFrom(event.relatedTarget);
      if (target === hovered && target !== next && !isAvailable(next)) {
        hovered = null;
        update();
      }
    });
    document.addEventListener("focusin", event => {
      const target = targetFrom(event.target);
      if (target) select(target);
    });
    if (selectOnClick) {
      document.addEventListener("click", event => {
        const target = targetFrom(event.target);
        if (target) select(target);
      });
    }
    document.addEventListener("scroll", () => update({ instant: true }), true);
    window.addEventListener("resize", () => update({ instant: true }), { passive: true });
    if (resizeHandle) {
      document.addEventListener("pointermove", event => {
        if (targetFrom(event.target)?.matches(resizeHandle)) update({ instant: true });
      }, { passive: true });
    }

    return {
      isAvailable, select, update,
      get selected() { return selected; },
      get hovered() { return hovered; }
    };
  }

  window.VGMManCursorSelector = Object.freeze({ attach, targetFrom });
})();


let tracks = [];
let selectedTrack = null;
let currentTrack = null;
let isPlaying = false;
let isLoading = false;
let isSeeking = false;
let currentMode = 'bgm';
let loopEnabled = window.re2TrialAppearance?.loop !== false;
let reverbEnabled = true;
let currentCategory = 'all';

function send(action, payload = {}) {
  payload.action = action;
  if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.re2play) {
    window.webkit.messageHandlers.re2play.postMessage(payload);
  }
}

// Resizable Sidebar (20% default, min 10%, max 45%)
const resizer = document.getElementById('sidebarResizer');
const sidebar = document.querySelector('.sidebar');
let isResizing = false;

function getStoredSidebarPct() {
  try {
    if (window.localStorage) {
      const val = localStorage.getItem('re2play_sidebar_pct');
      if (val) {
        const num = parseFloat(val);
        if (!isNaN(num) && num >= 10 && num <= 45) return num;
      }
    }
  } catch(e) {}
  return 20;
}

function setStoredSidebarPct(pct) {
  try {
    if (window.localStorage) {
      localStorage.setItem('re2play_sidebar_pct', pct);
    }
  } catch(e) {}
}

if (sidebar) {
  sidebar.style.width = getStoredSidebarPct() + '%';
}

if (resizer && sidebar) {
  resizer.addEventListener('mousedown', (e) => {
    isResizing = true;
    resizer.classList.add('active');
    document.body.style.cursor = 'col-resize';
    document.body.style.userSelect = 'none';
    e.preventDefault();
  });

  document.addEventListener('mousemove', (e) => {
    if (!isResizing) return;
    const workspace = document.querySelector('.workspace');
    if (!workspace) return;
    const rect = workspace.getBoundingClientRect();
    if (rect.width <= 0) return;
    const pct = ((e.clientX - rect.left) / rect.width) * 100;
    const clamped = Math.max(10, Math.min(45, pct));
    sidebar.style.width = clamped + '%';
    setStoredSidebarPct(clamped);
    resizeCanvas();
  });

  document.addEventListener('mouseup', () => {
    if (isResizing) {
      isResizing = false;
      resizer.classList.remove('active');
      document.body.style.cursor = '';
      document.body.style.userSelect = '';
      resizeCanvas();
    }
  });
}

// Classic Hi-Fi Spectrum & Oscilloscope Engine
const canvas = document.getElementById('visualizer');
const ctx = canvas.getContext('2d');
let canvasWidth = 0;
let canvasHeight = 0;
const dpr = window.devicePixelRatio || 1;

const NUM_BANDS = 32;
let spectrumLevels = new Float32Array(NUM_BANDS);
let peakLevels = new Float32Array(NUM_BANDS);
let peakHoldFrames = new Int32Array(NUM_BANDS);
let rawWaveform = new Float32Array(64);
let hasWaveData = false;
let analyzerRate = 0;
let vizDirty = true;
function resetAnalyzer(rate) {
  analyzerRate = rate;
  spectrumLevels.fill(0);
  peakLevels.fill(0);
  peakHoldFrames.fill(0);
  hasWaveData = false;
  wfCtx.clearRect(0, 0, wfCanvas.width, wfCanvas.height);
  vizDirty = true;
  const top = Math.min(20000, (rate || 44100) * 0.49);
  const labels = document.querySelectorAll('#stereoLabels span');
  labels.forEach((el, i) => {
    const f = 30 * Math.pow(top / 30, i / (labels.length - 1));
    el.textContent = f >= 1000 ? Number((f / 1000).toFixed(1)) + 'k' : Math.round(f);
  });
  document.querySelectorAll('.eq-fader-input').forEach((input, i) => {
    const unavailable = rate > 0 && [31.5,63,125,250,500,1000,2000,4000,8000,16000][i] >= rate / 2;
    input.disabled = unavailable;
    input.closest('.eq-band-col').title = unavailable ? 'Above the current source bandwidth' : '';
  });
}
let decayFrames = 0;
let vizMode = 'eq'; // 'eq' (Stereo VFD ladder), 'osc' (CRT Oscilloscope), 'waterfall'

// Dedicated offscreen buffer & High-Fidelity 256-color Spectral Thermal LUT
const wfCanvas = document.createElement('canvas');
const wfCtx = wfCanvas.getContext('2d');

const WF_LUT = new Uint8ClampedArray(256 * 4);
(function initWfLUT() {
  const stops = [
    { p: 0.00, c: [7, 10, 15, 0] },         // Deep transparent black deck
    { p: 0.10, c: [9, 24, 52, 180] },       // Midnight sapphire navy
    { p: 0.30, c: [14, 82, 160, 255] },     // Cobalt cyan
    { p: 0.52, c: [2, 132, 199, 255] },     // Sky blue
    { p: 0.72, c: [56, 189, 248, 255] },    // Electric cyan (#38bdf8)
    { p: 0.88, c: [186, 230, 253, 255] },   // Celestial ice (#bae6fd)
    { p: 1.00, c: [255, 255, 255, 255] }    // Supercharged solar white
  ];
  for (let i = 0; i < 256; i++) {
    const t = i / 255.0;
    let s0 = stops[0], s1 = stops[stops.length - 1];
    for (let k = 0; k < stops.length - 1; k++) {
      if (t >= stops[k].p && t <= stops[k + 1].p) {
        s0 = stops[k];
        s1 = stops[k + 1];
        break;
      }
    }
    const span = s1.p - s0.p || 1;
    const frac = (t - s0.p) / span;
    const idx = i * 4;
    WF_LUT[idx] = Math.round(s0.c[0] + (s1.c[0] - s0.c[0]) * frac);
    WF_LUT[idx + 1] = Math.round(s0.c[1] + (s1.c[1] - s0.c[1]) * frac);
    WF_LUT[idx + 2] = Math.round(s0.c[2] + (s1.c[2] - s0.c[2]) * frac);
    WF_LUT[idx + 3] = Math.round(s0.c[3] + (s1.c[3] - s0.c[3]) * frac);
  }
})();

function resizeCanvas() {
  const rect = canvas.getBoundingClientRect();
  if (rect.width === 0 || rect.height === 0) return;
  canvasWidth = Math.floor(rect.width);
  canvasHeight = Math.floor(rect.height);
  canvas.width = Math.floor(rect.width * dpr);
  canvas.height = Math.floor(rect.height * dpr);
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  vizDirty = true;

  if (wfCanvas.width !== canvas.width || wfCanvas.height !== canvas.height) {
    const tmp = document.createElement('canvas');
    tmp.width = wfCanvas.width;
    tmp.height = wfCanvas.height;
    if (tmp.width > 0 && tmp.height > 0) {
      tmp.getContext('2d').drawImage(wfCanvas, 0, 0);
    }
    wfCanvas.width = canvas.width;
    wfCanvas.height = canvas.height;
    if (tmp.width > 0 && tmp.height > 0) {
      wfCtx.drawImage(tmp, 0, 0, wfCanvas.width, wfCanvas.height);
    }
  }
}
window.addEventListener('resize', resizeCanvas);
if (window.ResizeObserver) {
  new ResizeObserver(resizeCanvas).observe(canvas);
}
resizeCanvas();

window.setVizMode = function(mode) {
  if (vizMode !== mode) {
    vizMode = mode;
    vizDirty = true;
    document.getElementById('vizBtnEq').classList.toggle('active', mode === 'eq');
    document.getElementById('vizBtnOsc').classList.toggle('active', mode === 'osc');
    document.getElementById('vizBtnWf').classList.toggle('active', mode === 'waterfall');

    const labels = document.getElementById('stereoLabels');
    if (labels) {
      labels.style.opacity = (mode === 'osc') ? '0' : '1';
    }

    const win = document.querySelector('.stereo-display-window');
    if (win) {
      win.classList.remove('mode-flash');
      void win.offsetWidth;
      win.classList.add('mode-flash');
    }

    showToast(
      mode === 'eq' ? 'Visualizer: 32-band spectrum' :
      mode === 'osc' ? 'Visualizer: CRT Vector Oscilloscope' :
      'Visualizer: High-Res FFT Spectral Waterfall',
      'audio'
    );
  }
};

function pushWaterfallSlice(bands) {
  if (wfCanvas.width === 0 || wfCanvas.height === 0) return;
  const w = wfCanvas.width;
  const h = wfCanvas.height;
  const shiftY = Math.max(1, Math.round(1.5 * dpr));

  // Shift raster downward smoothly
  wfCtx.drawImage(wfCanvas, 0, 0, w, h - shiftY, 0, shiftY, w, h - shiftY);

  // Smooth Hermite spline across 32 bands into high-density raster slice
  const slice = wfCtx.createImageData(w, shiftY);
  const data = slice.data;

  for (let x = 0; x < w; x++) {
    const pos = (x / (w - 1)) * (NUM_BANDS - 1);
    const i0 = Math.floor(pos);
    const i1 = Math.min(NUM_BANDS - 1, i0 + 1);
    const f = pos - i0;
    // Hermite smoothstep
    const s = f * f * (3 - 2 * f);
    const rawVal = bands[i0] * (1 - s) + bands[i1] * s;
    // Power gamma curve for expanded perceptual dynamic range
    const val = Math.pow(Math.max(0, Math.min(1, rawVal)), 0.72);
    const lutIdx = Math.min(255, Math.floor(val * 255)) * 4;

    const r = WF_LUT[lutIdx];
    const g = WF_LUT[lutIdx + 1];
    const b = WF_LUT[lutIdx + 2];
    const a = WF_LUT[lutIdx + 3];

    for (let sy = 0; sy < shiftY; sy++) {
      const p = (sy * w + x) * 4;
      data[p] = r;
      data[p + 1] = g;
      data[p + 2] = b;
      data[p + 3] = a;
    }
  }

  wfCtx.putImageData(slice, 0, 0);
}

window.updateVisualizerData = function(bands, wave) {
  vizDirty = true;
  decayFrames = 64;
  if (bands && bands.length > 0) {
    for (let i = 0; i < NUM_BANDS && i < bands.length; i++) {
      const val = Math.min(1.0, Math.max(0.0, bands[i]));
      if (val > spectrumLevels[i]) {
        spectrumLevels[i] = val; // Instant physical attack
      }
      if (val >= peakLevels[i]) {
        peakLevels[i] = val;
        peakHoldFrames[i] = 14;
      }
    }
  }

  if (wave && wave.length > 0) {
    for (let i = 0; i < 64 && i < wave.length; i++) {
      rawWaveform[i] = wave[i];
    }
    hasWaveData = true;
  }

  if (vizMode === 'waterfall' && bands && bands.length >= NUM_BANDS) {
    pushWaterfallSlice(bands);
  }
};

window.updateRealSpectrum = function(bands) {
  window.updateVisualizerData(bands, null);
};

function drawVisualizer() {
  requestAnimationFrame(drawVisualizer);
  if (canvasWidth === 0 || canvasHeight === 0) return;
  if (!vizDirty && (vizMode !== 'eq' || decayFrames === 0)) return;
  vizDirty = false;
  if (decayFrames > 0) decayFrames--;

  ctx.clearRect(0, 0, canvasWidth, canvasHeight);

  if (vizMode === 'eq') {
    // Vintage Hi-Fi Segmented Vacuum Fluorescent Display (VFD) Graphic EQ
    const totalW = canvasWidth;
    const h = canvasHeight;
    const numSegments = 14;
    const gapX = 2;
    const barW = (totalW - (NUM_BANDS - 1) * gapX) / NUM_BANDS;
    const segGapY = 1.5;
    const totalSegHeight = h - 6;
    const segH = (totalSegHeight - (numSegments - 1) * segGapY) / numSegments;

    // Faint horizontal dB reference grid lines
    ctx.strokeStyle = "rgba(255, 255, 255, 0.04)";
    ctx.lineWidth = 1;
    for (const frac of [0.25, 0.5, 0.75]) {
      const y = Math.round(h * frac);
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(totalW, y);
      ctx.stroke();
    }

    for (let i = 0; i < NUM_BANDS; i++) {
      const norm = spectrumLevels[i];
      const activeSegs = Math.min(numSegments, Math.floor(norm * (numSegments + 0.9)));
      const peakSeg = Math.min(numSegments - 1, Math.floor(peakLevels[i] * (numSegments - 1)));
      const x = i * (barW + gapX);

      for (let s = 0; s < numSegments; s++) {
        const segY = (h - 3) - (s + 1) * segH - s * segGapY;

        if (s < activeSegs) {
          if (s >= 12) {
            ctx.fillStyle = "rgba(255, 255, 255, 0.95)";
          } else if (s >= 8) {
            ctx.fillStyle = "rgba(224, 242, 254, 0.9)";
          } else {
            ctx.fillStyle = "rgba(125, 211, 252, 0.75)";
          }
          ctx.fillRect(x, segY, barW, segH);
        } else if (s === peakSeg && peakLevels[i] > 0.04) {
          ctx.fillStyle = "rgba(255, 255, 255, 0.98)";
          ctx.fillRect(x, segY, barW, segH);
        } else {
          ctx.fillStyle = "rgba(255, 255, 255, 0.035)";
          ctx.fillRect(x, segY, barW, segH);
        }
      }

      spectrumLevels[i] *= 0.88;
      if (spectrumLevels[i] < 0.001) spectrumLevels[i] = 0;

      if (peakHoldFrames[i] > 0) {
        peakHoldFrames[i]--;
      } else {
        peakLevels[i] -= 0.015;
        if (peakLevels[i] < 0) peakLevels[i] = 0;
      }
    }
  } else if (vizMode === 'osc') {
    // CRT Oscilloscope Vector Trace
    const w = canvasWidth;
    const h = canvasHeight;
    const midY = h / 2;

    // Dotted reticle grid
    ctx.strokeStyle = "rgba(56, 189, 248, 0.08)";
    ctx.lineWidth = 1;
    ctx.setLineDash([2, 4]);
    for (const frac of [0.2, 0.4, 0.6, 0.8]) {
      const y = Math.round(h * frac);
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(w, y);
      ctx.stroke();
    }
    for (const frac of [0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875]) {
      const x = Math.round(w * frac);
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x, h);
      ctx.stroke();
    }
    ctx.setLineDash([]);

    // Center zero-voltage reference
    ctx.strokeStyle = "rgba(56, 189, 248, 0.22)";
    ctx.beginPath();
    ctx.moveTo(0, midY);
    ctx.lineTo(w, midY);
    ctx.stroke();

    // Waveform phosphor beam
    if (isPlaying && hasWaveData && rawWaveform.length > 0) {
      ctx.save();
      ctx.shadowBlur = 8;
      ctx.shadowColor = "#38bdf8";
      ctx.strokeStyle = "#e0f2fe";
      ctx.lineWidth = 1.8;
      ctx.beginPath();

      const stepX = w / (rawWaveform.length - 1);
      for (let i = 0; i < rawWaveform.length; i++) {
        const x = i * stepX;
        const sample = rawWaveform[i];
        const y = midY - sample * (h * 0.44);
        if (i === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      }
      ctx.stroke();
      ctx.restore();
    } else {
      // Idle phosphor baseline
      ctx.save();
      ctx.shadowBlur = 4;
      ctx.shadowColor = "#38bdf8";
      ctx.strokeStyle = "rgba(224, 242, 254, 0.35)";
      ctx.lineWidth = 1.2;
      ctx.beginPath();
      ctx.moveTo(0, midY);
      ctx.lineTo(w, midY);
      ctx.stroke();
      ctx.restore();
    }

    ctx.fillStyle = "rgba(56, 189, 248, 0.6)";
    ctx.font = "9px " + getComputedStyle(document.body).fontFamily;
    ctx.fillText("MONO MIX", 8, 14);
    if (analyzerRate) ctx.fillText(`${(252000 / analyzerRate).toFixed(2)} ms span`, w - 86, 14);
  } else if (vizMode === 'waterfall') {
    // 1. Blit offscreen spectral waterfall raster
    ctx.drawImage(wfCanvas, 0, 0, canvasWidth, canvasHeight);

    // 2. Active incoming wavefront line (phosphor emitter at top edge)
    if (isPlaying) {
      ctx.save();
      ctx.shadowBlur = 8;
      ctx.shadowColor = "#38bdf8";
      ctx.fillStyle = "rgba(56, 189, 248, 0.65)";
      ctx.fillRect(0, 0, canvasWidth, 1.5);
      ctx.restore();
    }

    // 3. Faint logarithmic frequency dividers (aligned to ~63Hz, 250Hz, 1kHz, 4kHz, 16kHz)
    ctx.save();
    ctx.strokeStyle = "rgba(56, 189, 248, 0.08)";
    ctx.lineWidth = 1;
    ctx.setLineDash([2, 4]);
    for (const bandIdx of [4, 11, 18, 25]) {
      const x = Math.round((bandIdx / (NUM_BANDS - 1)) * canvasWidth);
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x, canvasHeight);
      ctx.stroke();
    }

    ctx.font = "9px " + getComputedStyle(document.body).fontFamily;
    ctx.fillStyle = "rgba(56, 189, 248, 0.7)";
    ctx.fillText("32 BANDS · NEWEST AT TOP", 8, 12);
    ctx.restore();
  }
}
drawVisualizer();

let playlistDurations = {};
function setDurationText(label, info) {
  if (!label) return;
  label.textContent = info ? formatTime(info.seconds) : '—';
  label.title = info ? (info.loop ? 'BGM: time to first marked loop boundary' : 'BGM: source sequence length') : 'BGM duration not available';
}
window.applyPlaylistDurations = function(values) {
  playlistDurations = values || {};
  document.querySelectorAll('.track-row').forEach(row =>
    setDurationText(row.querySelector('.playlist-duration'), playlistDurations[row.dataset.name]));
};
function editRoom(name, settings) {
  if (selectedTrack?.room && selectedTrack.name === name) send('mix', {name, ...settings});
}

window.showMix = function(mix) {
  if (!selectedTrack?.room || mix.name !== selectedTrack.name) return;
  const panel = document.getElementById('roomPanel');
  const focus = panel.contains(document.activeElement) ? document.activeElement.id : '';
  const edit = settings => editRoom(mix.name, settings);
  selectedTrack.silent = !mix.audible;
  selectedTrack.notes = mix.summary;
  document.getElementById('trackNotes').textContent = mix.summary;
  document.getElementById('trackLoc').textContent = 'Inspecting ' + mix.focus;
  panel.replaceChildren();
  panel.dataset.name = mix.name;
  panel.hidden = false;
  const add = (parent, tag, text, cls) => {
    const node = document.createElement(tag);
    if (text) node.textContent = text;
    if (cls) node.className = cls;
    parent.append(node);
    return node;
  };
  function button(parent, title, id, action) {
    const b = add(parent,'button',title,'btn-ghost');
    b.id = id;
    b.type = 'button';
    b.onclick = action;
    return b;
  }
  const bar = add(panel,'div','','mixBar');
  const selector = (label, id, list, value, change) => {
    const field = add(bar,'label',label);
    const select = add(field,'select');
    select.id = id;
    for (const [key,text] of list) select.add(new Option(text,key));
    select.value = String(value);
    select.onchange = () => change(select.value);
  };
  const desc = cmds => cmds.map(([ch,op,id,vol,pan]) => {
    const action = ['','start','stop','restart','pause','fade out'][op];
    const values = [vol ? 'vol ' + (vol-1) : '',pan ? 'pan ' + (pan-1) : ''].filter(Boolean).join(' ');
    return [['Main','Sub 1','Sub 2'][ch],action,values && (id ? 'P'+(id-1) : 'bank'),values].filter(Boolean).join(' ');
  }).join('  /  ');
  const options = [[-1,'Entry · table and bank'],[-2,'Manual · open muted programs'],
    ...mix.presets.map((p,i) => [i,(p.ram ? 'RAM · ' : '') + p.label + '  ·  ' + desc(p.commands)])];
  selector('Snapshot','mixPreset',options,mix.selected,value => edit({preset:Number(value)}));
  if (mix.references.length) selector('Compare','mixReference',mix.references.map(n => [n,n+'.SAP']),mix.reference,reference => edit({reference}));
  if (['R100-0B01','R101-41C0','R102-00FF'].includes(mix.name))
    button(bar,'Live Scenes','liveScenes',()=>window.openScenes(mix.name)).title='Stops playback and prepares rooms 100–102';
  button(bar,'Reset','mixReset',() => edit({preset:mix.selected}));
  const note = mix.selected >= 0 ? desc(mix.presets[mix.selected].commands) : mix.selected === -2
    ? 'Manual preview opens zero levels at 100. Reset restores this preset.' : 'Initial bank levels and estimated starting layers.';
  add(panel,'div',note,'mixHint');
  if (mix.ram) add(panel,'div','MAIN bank levels match ' + mix.ram + (mix.ram === 1 ? ' saved state.' : ' saved states.'),'mixWarning');
  if (mix.match) {
    const match = mix.match;
    const line = add(panel,'div','','mixHead');
    const msg = 'Best tested for ' + mix.reference + ' · ' + match.score.toFixed(3) + ' spectral similarity';
    add(line,'span',msg,'mixHint');
    if (match.current) add(line,'span','Current mix','mixWarning');
    else {
      const load = button(line,'Load ' + match.name,'loadMatch',() => {
        const target = tracks.find(t => t.name === match.name);
        if (!target) return;
        if (target.name !== mix.name) {
          document.getElementById('searchInput').value = '';
          renderTrackList();
          selectTrack(target);
          document.querySelector('.track-row.selected')?.scrollIntoView({block:'nearest'});
        }
        editRoom(target.name,{preset:match.preset,reference:mix.reference});
      });
      load.title = 'Replace mixer settings with '+match.label+' in '+match.name;
    }
  }
  if (!mix.audible) add(panel,'div','Silent snapshot. Enable a layer and raise its bank and program levels.','mixWarning');
  for (const layer of mix.layers) {
    const ch = layer.channel;
    const prefix = 'layer'+ch;
    const group = add(panel,'section','','mixGroup');
    const row = add(group,'div','','mixHead');
    const toggle = add(row,'input');
    toggle.type = 'checkbox';
    toggle.id = prefix;
    toggle.checked = layer.active;
    toggle.onchange = () => edit({channel:ch,active:toggle.checked});
    const title = ['Main','Sub 1','Sub 2'][ch] + ' · ' + layer.source;
    add(row,'label',title).htmlFor = prefix;
    add(row,'span',layer.bank === layer.source ? 'Local bank' : 'Bank 5 · '+layer.bank,'mixHint');
    if (layer.missing) add(row,'span',layer.missing + '/' + layer.notes + ' unresolved','mixWarning');
    if (mix.layers.length > 1) button(row,'Solo',prefix+'solo',() => edit({channel:ch,solo:true}));
    for (const strip of layer.strips) {
      const line = add(group,'div','','mixLine');
      const label = strip.id < 0 ? 'Bank' : 'P' + strip.id;
      add(line,'span',label);
      for (const prop of ['volume','pan']) {
        const field = add(line,'label',prop === 'volume' ? 'Vol' : 'Pan');
        const slider = add(field,'input');
        slider.type = 'range';
        slider.min = 0;
        slider.max = 127;
        slider.value = strip[prop];
        slider.id = prefix+'p'+strip.id+prop;
        slider.setAttribute('aria-label', title+' '+label+' '+prop);
        const value = add(field,'output',String(strip[prop]));
        slider.oninput = () => value.textContent = slider.value;
        slider.onchange = () => edit({channel:ch,strip:strip.id,volume:strip.volume,pan:strip.pan,[prop]:Number(slider.value)});
      }
      if (strip.id >= 0) button(line,'Only',prefix+'only'+strip.id,() => edit({channel:ch,only:strip.id}));
    }
  }
  add(panel,'div','Script blocks are alternative states. Layers start together. Matching banks share controls. Edits last until you leave Room Mixer.','mixHint');
  if (focus) document.getElementById(focus)?.focus({preventScroll:true});
  updatePlayerControls();
};

let savedBrowse = null;
window.studyLoading = function(loading) {
  const button = document.getElementById('subStudy');
  document.getElementById('roomMode').disabled = loading;
  button.disabled = loading;
  button.textContent = loading ? 'Indexing…' : button.getAttribute('aria-pressed') === 'true' ? 'Exit SUB Study' : 'SUB Study';
};
window.setLibrary = function(trackList) {
  playlistDurations = {};
  const study = !!trackList?.[0]?.study;
  const root = document.documentElement;
  const search = document.getElementById('searchInput');
  let selectedName = selectedTrack?.name;
  if (study !== root.classList.contains('sub-study')) {
    if (study) {
      savedBrowse = { selectedName, query: search.value, category: currentCategory };
      selectedName = trackList.find(t => t.source === selectedName)?.name;
      search.value = '';
      currentCategory = 'all';
    } else if (savedBrowse) {
      selectedName = savedBrowse.selectedName;
      search.value = savedBrowse.query;
      currentCategory = savedBrowse.category;
      savedBrowse = null;
    }
    root.classList.toggle('sub-study', study);
  }
  const rooms = !!trackList?.[0]?.room;
  if (study && rooms !== root.classList.contains('room-view')) search.value = '';
  root.classList.toggle('room-view',rooms);
  const roomMode = document.getElementById('roomMode');
  if (rooms && !selectedName) selectedName = trackList.find(t=>t.name==='R101-41C0')?.name;
  roomMode.setAttribute('aria-pressed',String(rooms));
  roomMode.textContent = rooms ? 'Exit Room Mixer' : 'Room Mixer';
  document.getElementById('roomPanel').hidden = true;
  document.getElementById('subStudy').setAttribute('aria-pressed', String(study && !rooms));
  window.studyLoading(false);
  tracks = trackList || [];
  selectedTrack = null;
  currentTrack = null;
  renderTrackList();
  if (tracks.length > 0) {
    selectTrack(tracks.find(t => t.name === selectedName) || tracks[0]);
    search.placeholder = rooms ? 'Find room, cue or SAP' : study ? 'Find SUB, SAP or bank' : `Search ${tracks.length} cues`;
    if (study) document.querySelector('.track-row.selected')?.scrollIntoView({block:'nearest'});
  } else {
    updatePlayerControls();
    setTimeout(() => { if (!tracks.length) openSourceModal(); }, 350);
  }
};

function setPlayerIcon(element, icon) {
  if (element.dataset.icon === icon) return;
  element.innerHTML = icon;
  element.dataset.icon = icon;
}

function updatePlayerControls() {
  const playBtnIcon = document.getElementById('playBtnIcon');
  const playBtnText = document.getElementById('playBtnText');
  const circleIcon = document.getElementById('circlePlayIcon');
  const circleBtn = document.querySelector('.play-btn-circle');
  const led = document.getElementById('stereoLed');
  const pauseIcon = '<path d="M6 19h4V5H6v14zm8-14v14h4V5h-4z"/>';
  const playIcon = '<path d="M8 5v14l11-7z"/>';
  const loadingIcon = '<path d="M12 4V2A10 10 0 0 0 2 12h2a8 8 0 0 1 8-8z" class="spin"/>';
  const selectedIsActive = !!currentTrack && currentTrack.name === selectedTrack?.name;
  document.getElementById('btnModeSap').textContent = selectedTrack?.study ? 'SAP candidate' : 'SAP recording';
  const playable = !!selectedTrack && (currentMode === 'bgm' ? !selectedTrack.silent : selectedTrack.hasSAP);
  document.getElementById('inspectPlay').disabled = !playable;
  document.getElementById('exportButton').disabled = !playable;
  document.getElementById('stopButton').disabled = !currentTrack;
  document.getElementById('sapHint').textContent = selectedTrack?.study
    ? 'No candidate recording. Select BGM synth.' : 'No recording for this cue. Select BGM.';
  document.getElementById('sapHint').hidden = !selectedTrack || playable || currentMode === 'bgm';
  setPlayerIcon(playBtnIcon, isLoading && selectedIsActive ? loadingIcon : isPlaying && selectedIsActive ? pauseIcon : playIcon);
  setPlayerIcon(circleIcon, isLoading ? loadingIcon : isPlaying ? pauseIcon : playIcon);
  const actionLabel = !selectedIsActive ? 'Play inspected track'
    : isLoading ? 'Cancel preparation' : isPlaying ? 'Pause inspected track'
    : lastPlaybackSync.duration > 0 ? 'Resume inspected track' : 'Play inspected track';
  if (playBtnText.textContent !== actionLabel) playBtnText.textContent = actionLabel;
  const jump = document.getElementById('inspectPlaying');
  jump.hidden = !currentTrack || selectedIsActive;
  if (circleBtn) {
    circleBtn.classList.toggle('playing', isPlaying);
    circleBtn.setAttribute('aria-label', isLoading ? 'Cancel pending playback' : isPlaying ? 'Pause now-playing track' : 'Play now-playing track');
  }
  if (led) led.className = 'stereo-led ' + (isLoading ? 'loading' : isPlaying ? 'playing' : 'off');
}

window.syncPlaybackClock = function(time) {
  if (!isPlaying || isSeeking) return;
  lastPlaybackSync.time = time;
  lastPlaybackSync.stamp = performance.now();
};

window.updatePlaybackState = function(state) {
  const wasLoading = isLoading;
  const wasPlaying = isPlaying;
  const previousTrackName = currentTrack?.name || '';
  isPlaying = state.isPlaying;
  isLoading = state.isLoading || false;
  currentMode = state.mode;
  if (state.trackName !== previousTrackName || !state.trackName) {
    currentTrack = tracks.find(t => t.name === state.trackName) || null;
    const title = document.getElementById('nowTitle');
    title.textContent = currentTrack?.title || 'No track';
    title.title = currentTrack?.title || '';
    document.getElementById('nowCode').textContent = currentTrack?.trackNumber || '--';
  }

  lastPlaybackSync.time = state.currentTime || 0;
  lastPlaybackSync.stamp = performance.now();
  lastPlaybackSync.duration = state.duration || 0;
  lastPlaybackSync.isPlaying = isPlaying;

  if (state.loopStart !== undefined) loopStartSec = state.loopStart;
  if (state.loopEnd !== undefined) loopEndSec = state.loopEnd;
  if (state.volumePercent !== undefined) {
    updateVolumeUI(state.volumePercent);
  }
  if (state.reverbEnabled !== undefined) reverbEnabled = !!state.reverbEnabled;
  if (state.loopEnabled !== undefined) {
    loopEnabled = state.loopEnabled;
    const btnLoop = document.getElementById('btnLoop');
    if (btnLoop) {
      btnLoop.classList.toggle('active', loopEnabled);
      btnLoop.setAttribute('aria-pressed', String(loopEnabled));
      btnLoop.title = state.loopKind === 'marked' ? 'Loop game-marked section (L)' : 'Repeat whole track (L)';
    }
  }

  const status = document.getElementById('prepareStatus');
  const failed = /failed|unavailable/i.test(state.playbackStatus || '');
  status.hidden = !isLoading && !failed;
  status.textContent = status.hidden ? '' : state.playbackStatus;
  if (state.sampleRate !== undefined && (state.sampleRate !== analyzerRate || previousTrackName !== state.trackName)) {
    resetAnalyzer(state.sampleRate);
  }
  syncMode(state);

  updatePlayerControls();

  const seek = document.getElementById('scrubber');
  seek.disabled = !(state.duration > 0);
  if (seek.disabled) {
    isSeeking = false;
    seek.value = 0;
    seek.style.setProperty('--scrub-pct', '0%');
    document.getElementById('timeCurrent').textContent = '0:00';
    document.getElementById('timeDuration').textContent = '0:00';
    document.getElementById('scrubberLoopRegion').style.display = 'none';
  } else {
    const scrubber = document.getElementById('scrubber');
    const loopRegion = document.getElementById('scrubberLoopRegion');
    if (scrubber) scrubber.max = state.duration;
    if (loopRegion) {
      if (loopEnabled && loopEndSec > loopStartSec && loopEndSec <= state.duration + 2.0) {
        const leftPct = (loopStartSec / state.duration) * 100;
        const widthPct = Math.min(100 - leftPct, ((loopEndSec - loopStartSec) / state.duration) * 100);
        loopRegion.style.left = `${leftPct}%`;
        loopRegion.style.width = `${widthPct}%`;
        loopRegion.style.display = 'block';
        loopRegion.title = `Loop: ${formatTime(loopStartSec)} → ${formatTime(loopEndSec)}`;
      } else {
        loopRegion.style.display = 'none';
      }
    }
    const durEl = document.getElementById('timeDuration');
    if (durEl) durEl.textContent = formatTime(state.duration);
    if (!isSeeking && !isPlaying) {
      if (scrubber) scrubber.value = state.currentTime;
      const curTimeEl = document.getElementById('timeCurrent');
      if (curTimeEl) curTimeEl.textContent = formatTime(state.currentTime);
      const pct = (state.currentTime / state.duration) * 100;
      if (scrubber) scrubber.style.setProperty('--scrub-pct', `${pct}%`);
    }
  }

  if (state.eqGains && state.eqGains.length === 10 && state.eqGains.some((value, index) => value !== eqGains[index])) {
    eqGains = [...state.eqGains];
    document.getElementById('eqPresetChoice').value = Object.keys(EQ_PRESETS)
      .find(key => EQ_PRESETS[key].every((gain, i) => gain === eqGains[i])) || 'custom';
    updateEqUI();
  }
  if (state.eqEnabled !== undefined) {
    eqEnabled = state.eqEnabled;
    syncEqBypass();
  }

  document.getElementById('nowStatus').textContent = currentTrack?.study && currentMode === 'sap'
    ? `${state.playbackStatus} · ${currentTrack.reference}` : state.playbackStatus;
  document.getElementById('nowStatus').title = state.playbackStatus;
  if (wasPlaying === isPlaying && wasLoading === isLoading && previousTrackName === state.trackName) return;
  document.querySelectorAll('.track-row').forEach(el => {
    const isThisPlaying = isPlaying && el.dataset.name === state.trackName;
    const isThisLoading = isLoading && el.dataset.name === state.trackName;
    const wasPlaying = el.classList.contains('playing');
    const wasLoading = el.classList.contains('loading');

    if (isThisPlaying !== wasPlaying || isThisLoading !== wasLoading) {
      el.classList.toggle('playing', isThisPlaying);
      el.classList.toggle('loading', isThisLoading);

      const playBox = el.querySelector('.track-play-box');
      if (playBox) playBox.innerHTML = rowTransport(el.dataset.code, isThisPlaying, isThisLoading);
    }
  });
};

window.setBGMInfo = function(info) {
  if (info.name !== selectedTrack?.name) return;
  const warning = document.getElementById('bankWarning');
  warning.hidden = !!selectedTrack.room || !info.missingNotes;
  warning.textContent = info.missingNotes
    ? `BGM bank missing programs for ${info.missingNotes} of ${info.noteCount} notes.` +
      (selectedTrack.hasSAP ? ' SAP recording available.' : '') : '';
  document.getElementById('cardSequence').textContent = info.sequenceNumber > 0
    ? `${info.sequenceNumber} of ${info.sequenceCount}` : info.sequenceCount > 1
    ? `Most events of ${info.sequenceCount}` : 'Single sequence';
  document.getElementById('trackBpm').textContent = `${info.bpm.toFixed(1)} BPM`;
  document.getElementById('trackDuration').textContent = `${info.duration.toFixed(1)}s`;
  document.getElementById('cardBpm').textContent = `${info.bpm.toFixed(1)} BPM`;
  document.getElementById('cardRes').textContent = `${info.resolution} Ticks/Qtr`;
  document.getElementById('cardTimeSig').textContent = `${info.timeSigNum} / ${info.timeSigDen}`;
  document.getElementById('cardLoop').textContent = info.loopStart != null
    ? `${info.loopStart} → ${info.loopEnd} Ticks`
    : 'One-shot';

  if (info.index) {
    document.getElementById('cardContainer').textContent = `${info.index.kind.toUpperCase()} BGM`;
    document.getElementById('cardVh').textContent = `0x${info.index.vhOffset.toString(16).toUpperCase()}`;
    document.getElementById('cardVb').textContent = `0x${info.index.vbOffset.toString(16).toUpperCase()}`;
  }
  if (info.vab) {
    document.getElementById('cardVab').textContent = `${info.vab.programs} Programs, ${info.vab.vags} Waves`;
    document.getElementById('cardSampleSize').textContent = `${(info.vab.sampleBytes / 1024).toFixed(1)} KB`;
  }
  document.getElementById('cardEvents').textContent = `${info.eventsCount} Events`;

};

function clearInspection() {
  document.getElementById('bankWarning').hidden = true;
  for (const id of ['trackBpm','trackDuration','cardBpm','cardRes','cardTimeSig','cardLoop',
                    'cardContainer','cardVh','cardVb','cardVab','cardSampleSize','cardEvents','cardSequence']) {
    document.getElementById(id).textContent = '—';
  }
}

function trackText(value) {
  return String(value ?? '').replace(/[&<>"']/g, char => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[char]);
}

const playlistAreas = [
  ['rpd', 'R.P.D. / City'], ['sewers', 'Sewers'],
  ['yard', 'Marshalling Yard'], ['lab', 'Laboratory'], ['other', 'Other']
];

function playlistArea(track) {
  const classify = value => {
    const text = (value || '').toLowerCase();
    const areas = [];
    if (/street encounter|rac[c]?oon city|police station|r\.p\.d\.|^the (front hall|library|first floor|second floor)(?:$| \()/.test(text)) areas.push('rpd');
    if (/marshalling yard/.test(text)) areas.push('yard');
    if (/sewer|water treatment|waterway|waste pool/.test(text)) areas.push('sewers');
    if (/\blab(?:oratory)?\b/.test(text)) areas.push('lab');
    return areas;
  };
  // Explicit catalog titles outrank labels inferred from cue-number ranges.
  const titleAreas = classify(track.title);
  const areas = titleAreas.length ? titleAreas : classify(track.playlistLocation);
  return areas.length > 1 ? 'rpd' : areas[0] || 'other';
}

function renderTrackList() {
  const container = document.getElementById('trackList');
  const playlist = document.documentElement.classList.contains('listening');
  container.tabIndex = playlist ? 0 : -1;
  container.setAttribute('aria-label', playlist ? 'Resident Evil 2 track columns' : 'Track list');
  container.replaceChildren();
  if (!tracks || tracks.length === 0) {
    container.innerHTML = `
      <div class="empty-sidebar">
        <div class="empty-disc-icon">
          <svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="3"/><circle cx="12" cy="12" r="6" stroke-dasharray="2 2"/></svg>
        </div>
        <div class="empty-title">Sidebar Not Populated</div>
        <div class="empty-subtitle">Original Redump CD-ROM dumps (.bin / .cue) or pre-extracted folder required.</div>
        <button class="empty-action-btn" onclick="openSourceModal()">
          <svg width="13" height="13" viewBox="0 0 24 24" fill="currentColor"><path d="M10 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"/></svg>
          Select Audio Source
        </button>
      </div>
    `;
    listeningCursor?.update({ instant: true });
    return;
  }

  const query = document.getElementById('searchInput').value.trim().toLowerCase();

  const filtered = tracks.filter(t => {
    const loc = (t.location || '').toLowerCase();
    const name = (t.name || '').toLowerCase();
    const title = (t.title || '').toLowerCase();
    if (!playlist) {
      if (currentCategory === 'main' && !t.isMain) return false;
      if (currentCategory === 'sub' && t.isMain) return false;
      if (currentCategory === 'rpd' && !loc.includes('r.p.d.')) return false;
      if (currentCategory === 'sewers' && !/sewer|water treatment|waterway|waste pool/.test(loc + ' ' + title)) return false;
      if (currentCategory === 'lab' && !loc.includes('lab')) return false;
    }
    if (!query) return true;
    return (t.study || "").toLowerCase().includes(query) || name.includes(query) || title.includes(query) || loc.includes(query) ||
      (playlist && (t.playlistLocation || "").toLowerCase().includes(query));
  });

  if (!filtered.length) {
    container.innerHTML = '<p class="empty-search" role="status">No matching tracks. Try a different search.</p>';
    listeningCursor?.update({ instant: true });
    return;
  }
  if (playlist) {
    const board = document.createElement('div');
    board.className = 'playlist-board';
    const groups = new Map(playlistAreas.map(([key]) => [key, []]));
    filtered.forEach(track => groups.get(playlistArea(track)).push(track));
    playlistAreas.forEach(([key, title]) => {
      const group = groups.get(key);
      if (!group.length) return;
      const column = document.createElement('section');
      column.className = 'playlist-column';
      column.setAttribute('aria-labelledby', 'playlist-heading-' + key);
      const heading = document.createElement('h2');
      heading.id = 'playlist-heading-' + key;
      heading.className = 'playlist-heading';
      heading.textContent = title;
      const count = document.createElement('small');
      count.textContent = group.length;
      heading.appendChild(count);
      const rows = document.createElement('div');
      rows.className = 'playlist-rows';
      group.forEach(track => rows.appendChild(makeTrackRow(track)));
      column.append(heading, rows);
      board.appendChild(column);
    });
    container.appendChild(board);
  } else {
    filtered.forEach(track => container.appendChild(makeTrackRow(track)));
  }
  listeningCursor?.update({ instant: true });
}

function rowTransport(code, isThisPlaying, isThisLoading) {
    let playBoxInner = '';
    if (isThisLoading) {
      playBoxInner = `
        <span class="track-num">${trackText(code)}</span>
        <button type="button" class="track-item-btn" tabindex="-1" title="Cancel">
          <svg class="spin" viewBox="0 0 24 24"><path d="M12 4V2A10 10 0 0 0 2 12h2a8 8 0 0 1 8-8z"/></svg>
        </button>
      `;
    } else if (isThisPlaying) {
      playBoxInner = `
        <div class="playing-eq-box" title="Playing">
          <span class="eq-bar bar-1"></span>
          <span class="eq-bar bar-2"></span>
          <span class="eq-bar bar-3"></span>
          <span class="eq-bar bar-4"></span>
        </div>
        <button type="button" class="track-item-btn" tabindex="-1" title="Pause">
          <svg viewBox="0 0 24 24"><path d="M6 19h4V5H6v14zm8-14v14h4V5h-4z"/></svg>
        </button>
      `;
    } else {
      playBoxInner = `
        <span class="track-num">${trackText(code)}</span>
        <button type="button" class="track-item-btn" tabindex="-1" title="Play">
          <svg viewBox="0 0 24 24"><path d="M8 5v14l11-7z"/></svg>
        </button>
      `;
    }

    return playBoxInner;
}

function makeTrackRow(t) {
    const isThisPlaying = isPlaying && currentTrack && currentTrack.name === t.name;
    const isThisLoading = isLoading && currentTrack && currentTrack.name === t.name;

    const row = document.createElement('div');
    row.className = `track-row ${selectedTrack && selectedTrack.name === t.name ? 'selected' : ''} ${isThisPlaying ? 'playing' : ''} ${isThisLoading ? 'loading' : ''}`;
    row.dataset.name = t.name;
    row.title = t.study || t.title || t.name;
    row.tabIndex = 0;
    row.setAttribute('role', 'button');
    row.setAttribute('aria-label', 'Play or pause ' + (t.title || t.name));
    row.addEventListener('keydown', event => {
      if (event.code !== 'Enter' && event.code !== 'Space') return;
      if (!event.repeat) onItemPlayClick(event, t.name);
      else event.preventDefault();
    });
    row.dataset.code = t.study ? t.trackNumber.split('-').pop() : t.trackNumber;
    row.onclick = (e) => {
      if (e.target.closest('.track-play-box')) return;
      selectTrack(t);
    };
    row.ondblclick = event => { if (!event.target.closest('.track-play-box')) playTrack(t); };

    row.innerHTML = `
      <div class="track-play-box" title="Play ${trackText(t.title)}">
        ${rowTransport(row.dataset.code, isThisPlaying, isThisLoading)}
      </div>
      <div class="track-meta">
        <div class="track-name">${trackText(t.title)}</div>
        <div class="track-info-sub">
          <span>${trackText(t.room ? t.name : t.study ? (t.reference || 'Unpaired') : t.name + '.BGM')}</span>
          <span>•</span>
          <span>${t.room ? (t.hasSAP ? 'Mix + SAP' : 'Mix') : t.study ? (t.reference ? 'Candidate' : 'BGM only') : (t.size / 1024).toFixed(0) + ' KB'}</span>
          ${t.hasSAP && !t.study ? '<span class="sap-badge">SAP</span>' : ''}
        </div>
      </div>
    `;
    const duration = document.createElement('span');
    duration.className = 'playlist-duration';
    setDurationText(duration, playlistDurations[t.name]);
    row.appendChild(duration);
    row.querySelector('.track-play-box').addEventListener('click', event => onItemPlayClick(event, t.name));
    return row;
}

function showToast(message, icon = 'info') {
  let container = document.getElementById('toastContainer');
  if (!container) {
    container = document.createElement('div');
    container.id = 'toastContainer';
    container.className = 'toast-container';
    document.body.appendChild(container);
  }

  const toast = document.createElement('div');
  toast.className = 'toast-item';
  let iconSvg = '';
  if (icon === 'flac') {
    iconSvg = '<svg width="13" height="13" viewBox="0 0 24 24" fill="#38bdf8"><path d="M19 9h-4V3H9v6H5l7 7 7-7zM5 18v2h14v-2H5z"/></svg>';
  } else if (icon === 'audio') {
    iconSvg = '<svg width="13" height="13" viewBox="0 0 24 24" fill="#38bdf8"><path d="M12 3v10.55c-.59-.34-1.27-.55-2-.55-2.21 0-4 1.79-4 4s1.79 4 4 4 4-1.79 4-4V7h4V3h-6z"/></svg>';
  } else {
    iconSvg = '<svg width="13" height="13" viewBox="0 0 24 24" fill="#38bdf8"><path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm1 15h-2v-6h2v6zm0-8h-2V7h2v2z"/></svg>';
  }
  toast.innerHTML = iconSvg;
  toast.setAttribute('role', 'status');
  const label = document.createElement('span');
  label.textContent = message;
  toast.appendChild(label);
  container.appendChild(toast);

  setTimeout(() => {
    toast.classList.add('toast-out');
    setTimeout(() => toast.remove(), 250);
  }, 2500);
}

function setMode(mode) {
  if (mode !== currentMode) send('setMode', { mode });
}

function syncMode(state) {
  const bgm = currentMode === 'bgm';
  for (const id of ['btnModeBgm', 'btnModeSap']) {
    const active = (id === 'btnModeBgm') === bgm;
    const button = document.getElementById(id);
    button.classList.toggle('active', active);
    button.setAttribute('aria-pressed', String(active));
  }
  document.getElementById('engineBadge').textContent = bgm ? 'BGM SYNTHESIS' : 'SAP RECORDING';
  document.getElementById('cardPipeline').textContent = bgm ? 'pQES + VAB' : 'MS-ADPCM';
  const format = state.sampleRate ? `${state.sampleRate / 1000} kHz · 16-bit ${state.channels === 1 ? 'mono' : 'stereo'}` : '';
  document.getElementById('cardFormat').textContent = format || (bgm ? '44.1 kHz · 16-bit stereo' : 'Source dependent');
  document.getElementById('cardTuning').textContent = !bgm ? 'As recorded'
    : selectedTrack?.study ? '1/128 semitone · event bends' : 'No global offset';
  document.getElementById('pipelineLabel').textContent = format || (bgm ? 'BGM synthesis' : 'SAP recording');
  syncReverbUI(reverbEnabled);
}

function syncLoopButton() {
  const button = document.getElementById('btnLoop');
  button.classList.toggle('active', loopEnabled);
  button.setAttribute('aria-pressed', String(loopEnabled));
}
function toggleLoop() {
  loopEnabled = !loopEnabled;
  syncLoopButton();
  send('setLoop', { enabled: loopEnabled });
  showToast(loopEnabled ? 'Loop repeat on' : 'Loop repeat off', 'audio');
}

function syncReverbUI(enabled) {
  reverbEnabled = !!enabled;
  const button = document.getElementById('reverbToggle');
  button.disabled = currentMode !== 'bgm';
  button.setAttribute('aria-pressed', String(!button.disabled && reverbEnabled));
  button.textContent = button.disabled ? 'Reverb —' : reverbEnabled ? 'Reverb on' : 'Reverb off';
  document.getElementById('cardReverb').textContent = button.disabled ? 'As recorded' : reverbEnabled ? 'Schroeder stereo' : 'Dry';
}
function toggleReverb() {
  if (currentMode !== 'bgm') return;
  syncReverbUI(!reverbEnabled);
  send('setReverb', { enabled: reverbEnabled });
  showToast(reverbEnabled ? 'Schroeder Stereo Reverb: Enabled' : 'Reverb Matrix: Bypassed (Dry)', 'audio');
}

function exportCurrent() {
  if (selectedTrack && !document.getElementById('exportButton').disabled) {
    send('exportFlac', { name: selectedTrack.name, mode: currentMode });
  }
}

function onItemPlayClick(event, trackName) {
  if (event) {
    event.stopPropagation();
    event.preventDefault();
    if (event.detail > 1) return;
  }
  const track = tracks.find(t => t.name === trackName);
  if (!track) return;
  selectTrack(track);

  togglePlaySelected();
}

function inspectRelated() {
  const other = tracks.find(t => t.name === selectedTrack?.related);
  if (!other) return;
  document.getElementById('searchInput').value = '';
  renderTrackList();
  selectTrack(other);
  document.querySelector('.track-row.selected')?.scrollIntoView({block:'nearest'});
}

function selectTrack(track) {
  selectedTrack = track;
  if (!track.room || document.getElementById('roomPanel').dataset.name !== track.name) document.getElementById('roomPanel').hidden = true;
  clearInspection();
  document.querySelectorAll('.track-row').forEach(el => {
    el.classList.toggle('selected', el.dataset.name === track.name);
  });

  document.getElementById('trackTypeTag').textContent = track.room ? 'ROOM MIXER · PS1' : track.study ? 'SUB STUDY · EXPERIMENTAL' : `${track.isMain ? 'MAIN STORY' : 'CUTSCENE CUE'} • ${track.name}`;
  document.getElementById('trackTitle').textContent = track.title;
  document.getElementById('trackLoc').textContent = track.study ? track.source + '.BGM' : track.location;
  document.getElementById('trackNotes').textContent = track.notes;
  document.getElementById('studyFinding').hidden = !track.finding;
  document.getElementById('findingText').textContent = track.finding || '';
  const other = document.getElementById('relatedCue');
  other.hidden = !track.related;
  other.textContent = track.related ? 'Inspect ' + track.related : '';
  const target = document.querySelector(".track-row.selected");
  if (target) listeningCursor.select(target, { keepHover: true });
  updatePlayerControls();
  send('inspectTrack', { name: track.name });
}

function inspectPlayingTrack() {
  if (!currentTrack) return;
  selectTrack(currentTrack);
  document.querySelector('.track-row.selected')?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
}

function playTrack(track) {
  if (currentMode === 'sap' && !track.hasSAP) {
    showToast('No SAP recording for this cue. Choose BGM.');
    return;
  }
  send('play', { name: track.name });
}

function toggleTransport() {
  if (!currentTrack && selectedTrack && (currentMode === 'bgm' || selectedTrack.hasSAP)) playTrack(selectedTrack);
  else send('togglePlayPause');
}

function togglePlaySelected() {
  if ((isLoading || lastPlaybackSync.duration > 0) && currentTrack && currentTrack.name === selectedTrack?.name) {
    send('togglePlayPause');
  } else if (selectedTrack) {
    playTrack(selectedTrack);
  }
}

// High-precision smooth continuous progress animation engine (100+ ticks/sec)
let lastPlaybackSync = {
  time: 0,
  stamp: performance.now(),
  duration: 0,
  isPlaying: false
};
let loopStartSec = 0;
let loopEndSec = 0;

function animateProgress() {
  if (lastPlaybackSync.isPlaying && !isSeeking && lastPlaybackSync.duration > 0) {
    const elapsed = (performance.now() - lastPlaybackSync.stamp) / 1000.0;
    let cur = lastPlaybackSync.time + elapsed;

    if (loopEnabled && loopEndSec > loopStartSec && cur >= loopEndSec) {
      const span = loopEndSec - loopStartSec;
      cur = loopStartSec + ((cur - loopStartSec) % span);
    } else if (cur > lastPlaybackSync.duration) {
      cur = lastPlaybackSync.duration;
    }

    const scrubber = document.getElementById('scrubber');
    if (scrubber) {
      scrubber.value = cur;
      const pct = Math.min(100, Math.max(0, (cur / lastPlaybackSync.duration) * 100));
      scrubber.style.setProperty('--scrub-pct', `${pct}%`);
    }
    const curTimeEl = document.getElementById('timeCurrent');
    if (curTimeEl) curTimeEl.textContent = formatTime(cur);
  }
  requestAnimationFrame(animateProgress);
}
requestAnimationFrame(animateProgress);

function onScrubInput(val) {
  isSeeking = true;
  const t = parseFloat(val);
  const scrubber = document.getElementById('scrubber');
  if (scrubber && lastPlaybackSync.duration > 0) {
    const pct = Math.min(100, Math.max(0, (t / lastPlaybackSync.duration) * 100));
    scrubber.style.setProperty('--scrub-pct', `${pct}%`);
  }
  document.getElementById('timeCurrent').textContent = formatTime(t);
}

function onScrubCommit(val) {
  isSeeking = false;
  const t = parseFloat(val);
  lastPlaybackSync.time = t;
  lastPlaybackSync.stamp = performance.now();
  send('seek', { time: t });
}

// --- 10-Band Graphic Equalizer Engine ---
let eqGains = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
let eqEnabled = true;

const EQ_PRESETS = {
  flat: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  bass: [6, 5, 3.5, 1.5, 0, 0, 0, 1, 2, 3],
  treble: [-2, -1, 0, 0, 1, 2, 4, 6, 7, 8],
  rpd: [5, 4, 2, -1, -2, 0, 2, 4, 5, 6],
  vocal: [-2, -1, 0, 2, 4, 5, 3, 1, 0, -1],
  electronic: [6, 4, 1, -2, -1, 1, 3, 5, 6, 7]
};

function onEqSliderInput(idx, val) {
  const g = parseFloat(val);
  eqGains[idx] = g;
  document.getElementById('eqPresetChoice').value = 'custom';
  updateEqUI();
  send('setEQ', { gains: eqGains, enabled: eqEnabled });
}

function updateEqUI() {
  for (let i = 0; i < 10; i++) {
    const val = eqGains[i] || 0;
    const input = document.getElementById(`eqSlider_${i}`);
    const badge = document.getElementById(`eqVal_${i}`);
    const col = document.getElementById(`eqCol_${i}`);
    if (input && Math.abs(parseFloat(input.value) - val) > 0.05) {
      input.value = val;
    }
    if (input) {
      input.parentElement.style.setProperty('--eq-thumb-offset', `${-(val / 12) * 34}px`);
      input.setAttribute('aria-valuetext', `${val.toFixed(1)} dB`);
    }
    if (badge) {
      badge.textContent = (val > 0 ? `+${val.toFixed(1)}` : val.toFixed(1)) + ' dB';
    }
    if (col) {
      col.classList.toggle('boosted', val > 0.5);
      col.classList.toggle('cut', val < -0.5);
    }
  }
}

// The native range remains the interaction/accessibility surface. Its visual thumb
// follows pointer input instantly and eases only for discrete value changes.
let draggingEqSlot;
function finishEqDrag() {
  draggingEqSlot?.classList.remove('is-dragging');
  draggingEqSlot = null;
}
document.querySelectorAll('.eq-fader-input').forEach(input => {
  const band = input.closest('.eq-band-col').querySelector('.eq-freq-label').textContent;
  input.setAttribute('aria-label', band.endsWith('k') ? band.slice(0,-1) + ' kilohertz equalizer gain' : band + ' Hz equalizer gain');
  input.setAttribute('aria-valuetext', '0.0 dB');
  input.addEventListener('pointerdown', () => {
    finishEqDrag();
    draggingEqSlot = input.parentElement;
    draggingEqSlot.classList.add('is-dragging');
  });
});
window.addEventListener('pointerup', finishEqDrag, true);
window.addEventListener('pointercancel', finishEqDrag, true);
window.addEventListener('blur', finishEqDrag);

function applyEqPreset(name) {
  const preset = EQ_PRESETS[name];
  if (!preset) return;
  eqGains = [...preset];
  document.getElementById('eqPresetChoice').value = name;
  updateEqUI();
  send('setEQ', { gains: eqGains, enabled: eqEnabled });
  showToast(`EQ Preset: ${name.toUpperCase()}`, 'audio');
}

function resetEq() {
  applyEqPreset('flat');
}

function syncEqBypass() {
  const btn = document.getElementById('eqBypassBtn');
  btn.textContent = eqEnabled ? 'EQ On' : 'EQ Off';
  btn.setAttribute('aria-pressed', String(eqEnabled));
  btn.classList.toggle('bypass', !eqEnabled);
}

function toggleEqBypass() {
  eqEnabled = !eqEnabled;
  syncEqBypass();
  send('setEQ', { gains: eqGains, enabled: eqEnabled });
  showToast(eqEnabled ? '10-Band Graphic EQ: Active' : '10-Band Graphic EQ: Bypassed', 'audio');
}

function setCategory(cat, btn) {
  currentCategory = cat;
  document.querySelectorAll('.cat-btn').forEach(b => {
    b.classList.toggle('active', b === btn);
    b.setAttribute('aria-pressed', String(b === btn));
  });
  renderTrackList();
}

function formatTime(s) {
  const m = Math.floor(s / 60);
  const sec = Math.floor(s % 60);
  return `${m}:${sec.toString().padStart(2, '0')}`;
}

const volumeButton = document.getElementById('volumeButton');
const volumePopup = document.getElementById('volumePopup');
const volumeSlider = document.getElementById('volumeSlider');
function updateVolumeUI(value) {
  volumeSlider.value = String(value);
  document.getElementById('volumeLevel').textContent = value + '%';
  volumeSlider.setAttribute('aria-valuetext', value === 0 ? 'Muted' : value + '%');
}
function setVolumePopup(open, restoreFocus = true) {
  volumePopup.hidden = !open;
  volumeButton.setAttribute('aria-expanded', String(open));
  if (open) volumeSlider.focus();
  else if (restoreFocus) volumeButton.focus();
  listeningCursor.update({ instant: true });
}
volumeButton.addEventListener('click', () => setVolumePopup(volumePopup.hidden));
volumeSlider.addEventListener('input', () => {
  const value = Number(volumeSlider.value);
  updateVolumeUI(value);
  send('setVolume', { volume: value / 100 });
});
document.addEventListener('pointerdown', e => {
  if (!volumePopup.hidden && !e.target.closest('.volume-control')) setVolumePopup(false, false);
});
volumePopup.addEventListener('focusout', e => {
  if (!volumePopup.hidden && e.relatedTarget && !e.relatedTarget.closest('.volume-control')) setVolumePopup(false, false);
});
const themeChoice = document.getElementById('themeChoice');
const layoutChoice = document.getElementById('layoutChoice');
const listeningCursorNode = document.getElementById('listeningCursor');
const listeningCursor = window.VGMManCursorSelector.attach({
  presentation: () => ({
    scope: document.documentElement.classList.contains('cursor-sliding') ? document.body : null,
    indicator: document.documentElement.classList.contains('cursor-sliding') ? listeningCursorNode : null
  }),
  fallbacks: () => [...document.querySelectorAll('.track-row.selected, .track-row.playing')],
  resizeHandle: ".sidebar-resizer",
  selectOnClick: true
});
function applyAppearance(theme, layout, save = false) {
  const selectedNode = document.activeElement;
  document.documentElement.classList.toggle('theme-spc', theme === 'spc');
  document.documentElement.classList.toggle('listening', layout === 'playlist' || layout === 'listening');
  themeChoice.value = theme === 'spc' ? 'spc' : 'original';
  layoutChoice.value = layout === 'playlist' || layout === 'listening' ? 'playlist' : 'full';
  renderTrackList();
  if (selectedNode?.dataset?.name) {
    [...document.querySelectorAll('.track-row')]
      .find(row => row.dataset.name === selectedNode.dataset.name && row.tabIndex === 0)?.focus();
  }
  listeningCursor.update({ instant: true });
  if (layoutChoice.value === 'full') resizeCanvas();
  if (save) send('saveAppearance', { theme: themeChoice.value, layout: layoutChoice.value });
}
themeChoice.addEventListener('change', () => applyAppearance(themeChoice.value, layoutChoice.value, true));
layoutChoice.addEventListener('change', () => applyAppearance(themeChoice.value, layoutChoice.value, true));
window.setPlaylistColumns = function(enabled) {
  const focus = document.activeElement?.dataset?.name;
  document.documentElement.classList.toggle('playlist-single', enabled === false);
  if (focus) document.activeElement.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  listeningCursor.update({ instant: true });
};
window.setSlidingCursor = function(enabled) {
  document.documentElement.classList.toggle('cursor-sliding', enabled === true);
  if (tracks.length) renderTrackList();
  listeningCursor.update({ instant: true });
};
const startupAppearance = window.re2TrialAppearance || {};
window.setSlidingCursor(startupAppearance.cursor === true);
window.setPlaylistColumns(startupAppearance.columns !== false);
applyAppearance(startupAppearance.theme, startupAppearance.layout);
syncLoopButton();
document.getElementById('trackList').addEventListener('keydown', event => {
  if (event.metaKey || event.altKey || event.ctrlKey || event.shiftKey) return;
  const horizontal = event.code === 'ArrowLeft' || event.code === 'ArrowRight';
  const vertical = event.code === 'ArrowUp' || event.code === 'ArrowDown';
  if (!horizontal && !vertical) return;
  const row = event.target.closest('.track-row');
  if (!row) {
    if (event.target === event.currentTarget && horizontal) {
      event.preventDefault();
      event.currentTarget.scrollBy({ left: (event.code === 'ArrowLeft' ? -1 : 1) * 190 });
    }
    return;
  }
  const column = row.closest('.playlist-column') || event.currentTarget;
  if (horizontal && column === event.currentTarget) return;
  const step = event.code === 'ArrowLeft' || event.code === 'ArrowUp' ? -1 : 1;
  const rows = Array.from(column.querySelectorAll('.track-row'));
  const index = rows.indexOf(row);
  let next = rows[index + step];
  if (horizontal) {
    const adjacent = step < 0 ? column.previousElementSibling : column.nextElementSibling;
    const adjacentRows = adjacent?.querySelectorAll('.track-row');
    next = adjacentRows?.[Math.min(index, adjacentRows.length - 1)];
  }
  if (!next) return;
  event.preventDefault();
  next.focus({ preventScroll: true });
  next.scrollIntoView({ block: 'nearest', inline: 'nearest' });
});
document.getElementById('searchInput').addEventListener('input', renderTrackList);

window.addEventListener('keydown', (e) => {
  if (document.getElementById('scenes')?.open) return;
  if (!volumePopup.hidden && e.code === 'Escape') {
    e.preventDefault();
    setVolumePopup(false);
    return;
  }
  const dialog = document.getElementById('sourceModal');
  if (dialog?.classList.contains('active')) {
    if (e.code === 'Escape') { e.preventDefault(); closeSourceModal(); }
    if (e.code === 'Tab') {
      const controls = [...dialog.querySelectorAll('button:not(:disabled), input:not(:disabled), a[href]')].filter(el => el.getClientRects().length);
      if (controls.length) {
        const index = controls.indexOf(document.activeElement);
        if (index < 0 || (e.shiftKey ? index === 0 : index === controls.length - 1)) {
          e.preventDefault();
          controls[e.shiftKey ? controls.length - 1 : 0].focus();
        }
      }
    }
    return;
  }
  if (e.defaultPrevented || e.repeat) return;
  if ((e.metaKey && !['ArrowLeft', 'ArrowRight'].includes(e.code)) || e.ctrlKey || e.altKey) return;
  if (e.target.matches('input, select, textarea, [contenteditable]') && e.code !== 'Escape') return;
  if (e.code === 'Space' && e.target.closest('button')) return;
  if (e.code === 'Escape') { e.preventDefault(); closeSourceModal(); }
  if (e.code === 'Space') { e.preventDefault(); toggleTransport(); }
  if (e.code === 'KeyL') { e.preventDefault(); toggleLoop(); }
  if (e.code === 'KeyR') { e.preventDefault(); toggleReverb(); }
  if (e.code === 'KeyE') { e.preventDefault(); exportCurrent(); }
  if (e.code === 'ArrowLeft' && e.metaKey) { e.preventDefault(); send('playPrev'); }
  if (e.code === 'ArrowRight' && e.metaKey) { e.preventDefault(); send('playNext'); }
});

// --- Source Modal & Redump Positive ID Engine ---
let sourceReturnFocus = null;
function openSourceModal() {
  const modal = document.getElementById('sourceModal');
  if (modal) {
    if (modal.classList.contains('active')) return;
    sourceReturnFocus = document.activeElement;
    modal.classList.add('active');
    document.querySelectorAll('header, .workspace, footer').forEach(node => { node.inert = true; });
    modal.querySelector('.modal-close-btn')?.focus();
  }
  send('openSourceModal');
}

function closeSourceModal() {
  const modal = document.getElementById('sourceModal');
  if (modal?.classList.contains('active')) {
    modal.classList.remove('active');
    document.querySelectorAll('header, .workspace, footer').forEach(node => { node.inert = false; });
    sourceReturnFocus?.focus();
    sourceReturnFocus = null;
  }
}

function handleModalBackdropClick(e) {
  if (e.target && e.target.id === 'sourceModal') {
    closeSourceModal();
  }
}

function browseDiscFile(discNum) {
  send('browseDiscFile', { disc: discNum });
}

function validateChecksum(discNum) {
  send('validateChecksum', { disc: discNum });
}

function loadDisc(discNum) {
  send('loadDisc', { disc: discNum });
}

function browseFolderDirectory() {
  send('browseFolderDirectory');
}

function loadFolderDirectory() {
  send('loadFolderDirectory');
}

// Backward-compatibility aliases
function browseDisc(discNum) { browseDiscFile(discNum); }
function quickMountDisc(discNum) { loadDisc(discNum); }
function browseCustomFolder() { browseFolderDirectory(); }

function copyHash(hash) {
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(hash).then(() => {
      showToast('Copied MD5 to clipboard: ' + hash.substring(0, 8) + '…', 'copy');
    }).catch(() => {
      showToast('MD5: ' + hash, 'copy');
    });
  } else {
    showToast('MD5: ' + hash, 'copy');
  }
}

window.updateSourceModalStatus = function(status) {
  if (!status) return;

  const activeNameEl = document.getElementById('modalActiveName');
  const activeCountEl = document.getElementById('modalActiveTrackCount');
  if (activeNameEl) activeNameEl.textContent = status.activeName || (status.activeRoot ? status.activeRoot.split('/').pop() : 'None');
  if (activeCountEl) activeCountEl.textContent = `${status.trackCount || 0} tracks`;

  // Update Disc 1 (Leon)
  if (status.disc1) {
    const d1 = status.disc1;
    const card1 = document.getElementById('cardDisc1');
    const pathInput1 = document.getElementById('disc1PathInput');
    const calcMD5El = document.getElementById('disc1CalcMD5');
    const badgeEl = document.getElementById('disc1MatchBadge');
    const pillEl = document.getElementById('disc1StatusPill');
    const validateBtn = document.getElementById('disc1ValidateBtn');
    const loadBtn = document.getElementById('disc1LoadBtn');

    if (pathInput1) pathInput1.value = d1.path || '';

    if (d1.calculatedMD5 && d1.calculatedMD5.length > 0) {
      if (calcMD5El) calcMD5El.textContent = d1.calculatedMD5;
      if (badgeEl) {
        if (d1.isMatch) {
          badgeEl.textContent = '✓ Redump Match';
          badgeEl.className = 'checksum-badge match';
        } else {
          badgeEl.textContent = '✕ Mismatch';
          badgeEl.className = 'checksum-badge mismatch';
        }
      }
    } else {
      if (calcMD5El) calcMD5El.textContent = 'Not validated yet';
      if (badgeEl) {
        badgeEl.textContent = 'Unverified';
        badgeEl.className = 'checksum-badge unverified';
      }
    }

    if (pillEl) {
      if (d1.isMounted) {
        pillEl.textContent = 'Active';
        pillEl.className = 'disc-status-pill active';
      } else {
        pillEl.textContent = d1.path ? 'Ready' : 'Unmounted';
        pillEl.className = 'disc-status-pill idle';
      }
    }
    if (card1) card1.classList.toggle('active-source', !!d1.isMounted);

    const hasPath = !!(d1.path && d1.path.length > 0);
    if (validateBtn) validateBtn.disabled = !hasPath;
    if (loadBtn) loadBtn.disabled = !hasPath;
  }

  // Update Disc 2 (Claire)
  if (status.disc2) {
    const d2 = status.disc2;
    const card2 = document.getElementById('cardDisc2');
    const pathInput2 = document.getElementById('disc2PathInput');
    const calcMD5El = document.getElementById('disc2CalcMD5');
    const badgeEl = document.getElementById('disc2MatchBadge');
    const pillEl = document.getElementById('disc2StatusPill');
    const validateBtn = document.getElementById('disc2ValidateBtn');
    const loadBtn = document.getElementById('disc2LoadBtn');

    if (pathInput2) pathInput2.value = d2.path || '';

    if (d2.calculatedMD5 && d2.calculatedMD5.length > 0) {
      if (calcMD5El) calcMD5El.textContent = d2.calculatedMD5;
      if (badgeEl) {
        if (d2.isMatch) {
          badgeEl.textContent = '✓ Redump Match';
          badgeEl.className = 'checksum-badge match';
        } else {
          badgeEl.textContent = '✕ Mismatch';
          badgeEl.className = 'checksum-badge mismatch';
        }
      }
    } else {
      if (calcMD5El) calcMD5El.textContent = 'Not validated yet';
      if (badgeEl) {
        badgeEl.textContent = 'Unverified';
        badgeEl.className = 'checksum-badge unverified';
      }
    }

    if (pillEl) {
      if (d2.isMounted) {
        pillEl.textContent = 'Active';
        pillEl.className = 'disc-status-pill active';
      } else {
        pillEl.textContent = d2.path ? 'Ready' : 'Unmounted';
        pillEl.className = 'disc-status-pill idle';
      }
    }
    if (card2) card2.classList.toggle('active-source', !!d2.isMounted);

    const hasPath = !!(d2.path && d2.path.length > 0);
    if (validateBtn) validateBtn.disabled = !hasPath;
    if (loadBtn) loadBtn.disabled = !hasPath;
  }

  // Update Folder
  if (status.folder) {
    const f = status.folder;
    const cardF = document.getElementById('cardFolder');
    const pathInputF = document.getElementById('folderPathInput');
    const pillF = document.getElementById('folderStatusPill');
    const loadBtn = document.getElementById('folderLoadBtn');

    if (pathInputF) pathInputF.value = f.path || '';
    if (pillF) {
      if (f.isMounted) {
        pillF.textContent = 'Active';
        pillF.className = 'disc-status-pill active';
      } else {
        pillF.textContent = f.path ? 'Ready' : 'Unmounted';
        pillF.className = 'disc-status-pill idle';
      }
    }
    if (cardF) cardF.classList.toggle('active-source', !!f.isMounted);
    if (loadBtn) loadBtn.disabled = !(f.path && f.path.length > 0);
  }
};

window.setSourceVerificationProgress = function(info) {
  if (!info) return;
  const discNum = info.disc || 1;
  const progressBox = document.getElementById(discNum === 2 ? 'disc2Progress' : 'disc1Progress');
  const textEl = document.getElementById(discNum === 2 ? 'disc2ProgressText' : 'disc1ProgressText');
  const pctEl = document.getElementById(discNum === 2 ? 'disc2ProgressPct' : 'disc1ProgressPct');
  const fillEl = document.getElementById(discNum === 2 ? 'disc2ProgressFill' : 'disc1ProgressFill');

  if (!progressBox) return;

  if (info.step === 'done') {
    if (fillEl) fillEl.style.width = '100%';
    if (pctEl) pctEl.textContent = '100%';
    if (textEl) textEl.textContent = info.text || 'Complete!';
    setTimeout(() => {
      progressBox.style.display = 'none';
    }, 2000);
    return;
  }

  if (info.step === 'error') {
    if (textEl) textEl.textContent = info.text || 'Error occurred';
    setTimeout(() => {
      progressBox.style.display = 'none';
    }, 3000);
    return;
  }

  progressBox.style.display = 'flex';
  const pct = Math.min(100, Math.max(0, Math.round((info.progress || 0) * 100)));
  if (fillEl) fillEl.style.width = pct + '%';
  if (pctEl) pctEl.textContent = pct + '%';
  if (textEl) textEl.textContent = info.text || 'Processing…';
};

send('ready');
</script>
\#(SceneWeb.html)
</body>
</html>
"""#
    }
}
