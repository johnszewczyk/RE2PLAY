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
  --text-muted: #8b8f9a;
  --text-sub: #585c67;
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
  min-width: 10%;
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
  padding: 24px 28px;
  gap: 20px;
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

/* Synthesis Loading Gauge Panel */
.synthesis-gauge-wrap {
  display: none;
  background: #0b0d12;
  border: 1px solid var(--accent-dim);
  border-radius: 6px;
  padding: 10px 14px;
  box-shadow: 0 0 16px var(--accent-soft);
  flex-direction: column;
  gap: 6px;
  margin-top: 2px;
  animation: fadeIn 0.2s ease;
}
.synthesis-gauge-wrap.active {
  display: flex;
}
@keyframes fadeIn {
  from { opacity: 0; transform: translateY(-3px); }
  to { opacity: 1; transform: translateY(0); }
}
.gauge-top-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-family: var(--font-mono);
  font-size: 10.5px;
}
.gauge-stage-wrap {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--accent-cyan);
  font-weight: 600;
  letter-spacing: 0.3px;
}
.gauge-spin-pip {
  width: 8px;
  height: 8px;
  border: 2px solid var(--accent-cyan);
  border-top-color: transparent;
  border-radius: 50%;
  animation: spin 0.6s linear infinite;
  display: inline-block;
}
.gauge-pct-badge {
  font-family: var(--font-mono);
  font-size: 11px;
  font-weight: 700;
  color: #fff;
  background: var(--accent-soft);
  border: 1px solid var(--accent-dim);
  padding: 1px 7px;
  border-radius: 4px;
}
.gauge-meter-track {
  width: 100%;
  height: 8px;
  background: #151820;
  border-radius: 4px;
  overflow: hidden;
  position: relative;
  border: 1px solid rgba(255, 255, 255, 0.06);
}
.gauge-meter-fill {
  height: 100%;
  width: 0%;
  background: linear-gradient(90deg, #0284c7, var(--accent-cyan));
  background-size: 200% 100%;
  box-shadow: 0 0 10px var(--accent-glow);
  border-radius: 3px;
  transition: width 0.12s ease-out;
  position: relative;
}
.gauge-meter-fill::after {
  content: "";
  position: absolute;
  top: 0; left: 0; right: 0; bottom: 0;
  background: linear-gradient(
    90deg,
    rgba(255, 255, 255, 0) 0%,
    rgba(255, 255, 255, 0.4) 50%,
    rgba(255, 255, 255, 0) 100%
  );
  animation: shimmerSweep 1.2s infinite linear;
}
@keyframes shimmerSweep {
  0% { transform: translateX(-100%); }
  100% { transform: translateX(100%); }
}
.gauge-milestones {
  display: flex;
  justify-content: space-between;
  font-size: 8.5px;
  color: var(--text-sub);
  font-family: var(--font-mono);
  letter-spacing: 0.3px;
  padding: 0 2px;
}
.gauge-milestones span.passed {
  color: var(--accent-cyan);
  font-weight: 600;
  text-shadow: 0 0 6px var(--accent-glow);
}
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
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-size: 10px;
  font-family: var(--font-mono);
  letter-spacing: 0.5px;
  padding: 0 4px 8px 4px;
  border-bottom: 1px solid rgba(255, 255, 255, 0.06);
}
.eq-brand-wrap {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}
.eq-led {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--accent-cyan);
  box-shadow: 0 0 6px var(--accent-cyan);
  display: inline-block;
  transition: all 0.25s ease;
}
.eq-led.bypass {
  background: #64748b;
  box-shadow: none;
}
.eq-title {
  font-weight: 700;
  color: #f1f5f9;
  letter-spacing: 0.5px;
}
.eq-presets-wrap {
  display: flex;
  align-items: center;
  gap: 4px;
  margin-left: 8px;
}
.eq-preset-chip {
  background: rgba(255, 255, 255, 0.05);
  border: 1px solid rgba(255, 255, 255, 0.1);
  color: #94a3b8;
  padding: 2px 7px;
  border-radius: 3px;
  font-size: 9.5px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.15s ease;
}
.eq-preset-chip:hover {
  background: rgba(255, 255, 255, 0.12);
  color: #f8fafc;
}
.eq-preset-chip.active {
  background: var(--accent-soft);
  color: var(--accent-cyan);
  border-color: var(--accent-dim);
  font-weight: 700;
  box-shadow: 0 0 6px var(--accent-soft);
}
.eq-actions-wrap {
  display: flex;
  align-items: center;
  gap: 6px;
}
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

/* EQ Rack Sliders Container */
.eq-rack-body {
  position: relative;
  display: grid;
  grid-template-columns: repeat(10, 1fr);
  gap: 8px;
  padding: 8px 4px 2px 4px;
  background: #08090b;
  border: 1px solid rgba(255, 255, 255, 0.06);
  border-radius: 4px;
  box-shadow: inset 0 2px 6px rgba(0, 0, 0, 0.7);
}
.eq-center-guideline {
  position: absolute;
  top: 67px;
  left: 8px;
  right: 8px;
  height: 1px;
  background: rgba(56, 189, 248, 0.25);
  border-top: 1px dashed rgba(56, 189, 248, 0.35);
  pointer-events: none;
  z-index: 1;
}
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
  color: #64748b;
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
  -webkit-appearance: none;
  appearance: none;
  width: 86px;
  height: 26px;
  background: transparent;
  outline: none;
  transform: rotate(-90deg);
  transform-origin: center center;
  cursor: pointer;
  margin: 0;
  z-index: 3;
}
.eq-fader-input::-webkit-slider-runnable-track {
  width: 100%;
  height: 2px;
  background: transparent;
}
.eq-fader-input::-webkit-slider-thumb {
  -webkit-appearance: none;
  appearance: none;
  width: 18px;
  height: 12px;
  border-radius: 2px;
  background: linear-gradient(180deg, #2b3548 0%, #151b26 100%);
  border: 1px solid rgba(56, 189, 248, 0.55);
  box-shadow: 0 0 6px rgba(0, 0, 0, 0.9), 0 0 6px rgba(56, 189, 248, 0.35);
  cursor: ns-resize;
  position: relative;
  transition: transform 0.28s cubic-bezier(0.34, 1.4, 0.64, 1), box-shadow 0.15s ease, background 0.15s ease, border-color 0.15s ease;
}
.eq-fader-input:hover::-webkit-slider-thumb {
  border-color: #7dd3fc;
  background: linear-gradient(180deg, #3d4c67 0%, #1e2636 100%);
  box-shadow: 0 0 10px var(--accent-cyan);
}
.eq-fader-input:active::-webkit-slider-thumb {
  background: var(--accent-cyan);
  box-shadow: 0 0 14px var(--accent-cyan);
}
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
  grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));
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
  height: 68px;
  background: var(--bg-sidebar);
  border-top: 1px solid var(--border);
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 20px;
  flex-shrink: 0;
  gap: 16px;
}
.player-left {
  display: flex;
  align-items: center;
  gap: 10px;
  width: 220px;
  min-width: 150px;
}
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

/* Center Player Controls */
.player-center {
  flex: 1;
  max-width: 480px;
  min-width: 220px;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
}
.controls-row {
  display: flex;
  align-items: center;
  gap: 14px;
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
  width: 32px;
}
.time-text.right { text-align: right; }
.scrubber-wrap {
  position: relative;
  flex: 1;
  display: flex;
  align-items: center;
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

/* Right Player Options */
.player-right {
  display: flex;
  align-items: center;
  gap: 12px;
  width: 220px;
  min-width: 150px;
  justify-content: flex-end;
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
.volume-slider-bar {
  width: 60px;
  -webkit-appearance: none;
  height: 3px;
  border-radius: 2px;
  background: rgba(255, 255, 255, 0.12);
  outline: none;
  transition: background 0.15s ease;
}
.volume-slider-bar:hover {
  background: rgba(255, 255, 255, 0.22);
}
.volume-slider-bar::-webkit-slider-thumb {
  -webkit-appearance: none;
  width: 9px;
  height: 9px;
  border-radius: 50%;
  background: var(--accent-cyan);
  box-shadow: 0 0 6px var(--accent-glow);
  cursor: pointer;
  transition: transform 0.15s cubic-bezier(0.16, 1, 0.3, 1), box-shadow 0.15s ease;
}
.volume-slider-bar:hover::-webkit-slider-thumb {
  transform: scale(1.3);
  box-shadow: 0 0 10px var(--accent-cyan);
}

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
</style>
</head>
<body>

<header>
  <div class="brand">
    <span class="brand-name">RE2PLAY</span>
    <span class="brand-badge" id="engineBadge">SPU SYNTHESIS</span>
  </div>
  <div class="header-actions">
    <button class="btn-ghost" onclick="openSourceModal()">
      <svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M10 4H4c-1.1 0-2 .9-2 2v12c0 1.1.9 2 2 2h16c1.1 0 2-.9 2-2V8c0-1.1-.9-2-2-2h-8l-2-2z"/></svg>
      Audio Source
    </button>
    <button class="btn-ghost" onclick="send('batchExport')">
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
    <div class="category-bar">
      <button class="cat-btn active" onclick="setCategory('all', this)">All</button>
      <button class="cat-btn" onclick="setCategory('main', this)">Main Story</button>
      <button class="cat-btn" onclick="setCategory('sub', this)">Cutscenes</button>
      <button class="cat-btn" onclick="setCategory('rpd', this)">R.P.D.</button>
      <button class="cat-btn" onclick="setCategory('lab', this)">Lab</button>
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
            <span class="track-badge-tag" id="trackTypeTag">MAIN STORY THEME • MAIN0C</span>
            <button type="button" id="inspectPlaying" class="inspect-playing" onclick="inspectPlayingTrack()" hidden>Inspect Now Playing</button>
          </div>
          <h1 class="track-main-title" id="trackTitle">Secure Place (Save Room Theme)</h1>
          <div class="track-location-meta" id="trackLocMeta">
            <span id="trackLoc">R.P.D. & Lab Save Rooms</span>
            <span>•</span>
            <span id="trackDuration">28.8s</span>
            <span>•</span>
            <span id="trackBpm">70.0 BPM</span>
          </div>
        </div>
      </div>
      <p class="track-notes-text" id="trackNotes">
        The iconic sanctuary theme featuring electric piano and warm synthesized strings. Offers brief relief from the horrors of Raccoon City beside item boxes and typewriters.
      </p>
      <div class="header-actions-row">
        <button class="btn-action" onclick="togglePlaySelected()">
          <svg id="playBtnIcon" width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg>
          <span id="playBtnText">Play inspected track</span>
        </button>
        <div class="segmented-control">
          <button class="seg-btn active" id="btnModeBgm" onclick="setMode('bgm')">Synthesized SPU</button>
          <button class="seg-btn" id="btnModeSap" onclick="setMode('sap')">Recorded Audio (SAP)</button>
        </div>
        <button class="btn-outline" onclick="exportCurrent()" title="Export clean, un-equalized vanilla FLAC (Level 8)">
          <svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M19 9h-4V3H9v6H5l7 7 7-7zM5 18v2h14v-2H5z"/></svg>
          Export FLAC
        </button>
      </div>

      <!-- Hi-Fi Synthesis & Calibration Gauge -->
      <div class="synthesis-gauge-wrap" id="synthesisGaugeWrap">
        <div class="gauge-top-row">
          <div class="gauge-stage-wrap">
            <span class="gauge-spin-pip"></span>
            <span id="gaugeStageText">pQES Parse & Header Extraction</span>
          </div>
          <span class="gauge-pct-badge" id="gaugePct">0%</span>
        </div>
        <div class="gauge-meter-track">
          <div class="gauge-meter-fill" id="gaugeMeterFill"></div>
        </div>
        <div class="gauge-milestones" id="gaugeMilestones">
          <span id="mile0" class="passed">01 PARSE</span>
          <span id="mile1">02 VAB ADPCM</span>
          <span id="mile2">03 24-VOICE MIX</span>
          <span id="mile3">04 SCHROEDER MATRIX</span>
          <span id="mile4">05 READY</span>
        </div>
      </div>
    </div>

    <!-- Classic Hi-Fi Stereo Component Deck -->
    <div class="stereo-deck">
      <div class="stereo-header">
        <div class="stereo-brand-wrap">
          <span class="stereo-led off" id="stereoLed"></span>
          <span>STEREO SPECTRUM ANALYZER</span>
          <div class="stereo-modes">
            <button class="viz-btn active" id="vizBtnEq" onclick="setVizMode('eq')">Stereo EQ</button>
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
          <span class="eq-led" id="eqLed"></span>
          <span class="eq-title">10-BAND STEREO GRAPHIC EQUALIZER</span>
          <div class="eq-presets-wrap">
            <button class="eq-preset-chip active" onclick="applyEqPreset('flat', this)">Flat</button>
            <button class="eq-preset-chip" onclick="applyEqPreset('bass', this)">Bass+</button>
            <button class="eq-preset-chip" onclick="applyEqPreset('treble', this)">Treble+</button>
            <button class="eq-preset-chip" onclick="applyEqPreset('rpd', this)">RPD Gothic</button>
            <button class="eq-preset-chip" onclick="applyEqPreset('vocal', this)">Vocal</button>
            <button class="eq-preset-chip" onclick="applyEqPreset('electronic', this)">Club</button>
          </div>
        </div>
        <div class="eq-actions-wrap">
          <button class="eq-toggle-btn" id="eqBypassBtn" onclick="toggleEqBypass()">ACTIVE</button>
          <button class="eq-reset-btn" onclick="resetEq()">Reset 0 dB</button>
        </div>
      </div>

      <div class="eq-rack-body">
        <div class="eq-center-guideline"></div>
        <!-- 10 Frequency Faders -->
        <div class="eq-band-col" id="eqCol_0">
          <span class="eq-readout-badge" id="eqVal_0">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_0" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(0, this.value)">
          </div>
          <span class="eq-freq-label">31.5</span>
        </div>
        <div class="eq-band-col" id="eqCol_1">
          <span class="eq-readout-badge" id="eqVal_1">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_1" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(1, this.value)">
          </div>
          <span class="eq-freq-label">63</span>
        </div>
        <div class="eq-band-col" id="eqCol_2">
          <span class="eq-readout-badge" id="eqVal_2">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_2" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(2, this.value)">
          </div>
          <span class="eq-freq-label">125</span>
        </div>
        <div class="eq-band-col" id="eqCol_3">
          <span class="eq-readout-badge" id="eqVal_3">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_3" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(3, this.value)">
          </div>
          <span class="eq-freq-label">250</span>
        </div>
        <div class="eq-band-col" id="eqCol_4">
          <span class="eq-readout-badge" id="eqVal_4">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_4" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(4, this.value)">
          </div>
          <span class="eq-freq-label">500</span>
        </div>
        <div class="eq-band-col" id="eqCol_5">
          <span class="eq-readout-badge" id="eqVal_5">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_5" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(5, this.value)">
          </div>
          <span class="eq-freq-label">1k</span>
        </div>
        <div class="eq-band-col" id="eqCol_6">
          <span class="eq-readout-badge" id="eqVal_6">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_6" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(6, this.value)">
          </div>
          <span class="eq-freq-label">2k</span>
        </div>
        <div class="eq-band-col" id="eqCol_7">
          <span class="eq-readout-badge" id="eqVal_7">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_7" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(7, this.value)">
          </div>
          <span class="eq-freq-label">4k</span>
        </div>
        <div class="eq-band-col" id="eqCol_8">
          <span class="eq-readout-badge" id="eqVal_8">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_8" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(8, this.value)">
          </div>
          <span class="eq-freq-label">8k</span>
        </div>
        <div class="eq-band-col" id="eqCol_9">
          <span class="eq-readout-badge" id="eqVal_9">0.0 dB</span>
          <div class="eq-fader-slot">
            <div class="eq-track-groove"></div>
            <input type="range" class="eq-fader-input" id="eqSlider_9" min="-12" max="12" step="0.5" value="0"
                   oninput="onEqSliderInput(9, this.value)">
          </div>
          <span class="eq-freq-label">16k</span>
        </div>
      </div>
    </div>

    <!-- Neat Attribute Grid -->
    <div class="cards-grid">
      <div class="card">
        <div class="card-title">Acoustic Specifications</div>
        <div class="row"><span class="row-label">Pipeline</span><span class="row-value" id="cardPipeline">SPU Sequence Synthesis</span></div>
        <div class="row"><span class="row-label">Output Format</span><span class="row-value" id="cardFormat">44.1 kHz • 16-Bit Stereo</span></div>
        <div class="row"><span class="row-label">Tuning</span><span class="row-value" id="cardTuning">+1.0 semitone offset</span></div>
        <div class="row"><span class="row-label">Reverb</span><span class="row-value" id="cardReverb">Schroeder Stereo Matrix</span></div>
        <div class="row"><span class="row-label">Hardware parity</span><span class="row-value">Not verified</span></div>
      </div>

      <div class="card">
        <div class="card-title">Musical Structure (BGM)</div>
        <div class="row"><span class="row-label">Tempo</span><span class="row-value" id="cardBpm">70.0 BPM</span></div>
        <div class="row"><span class="row-label">Resolution</span><span class="row-value" id="cardRes">48 Ticks / Quarter</span></div>
        <div class="row"><span class="row-label">Time Signature</span><span class="row-value" id="cardTimeSig">4 / 4</span></div>
        <div class="row"><span class="row-label">Loop Range</span><span class="row-value" id="cardLoop">3 → 1539 Ticks</span></div>
        <div class="row"><span class="row-label">MIDI Events</span><span class="row-value" id="cardEvents">75 Events</span></div>
      </div>

      <div class="card">
        <div class="card-title">Container Architecture</div>
        <div class="row"><span class="row-label">Format</span><span class="row-value" id="cardContainer">INDEXED MAIN BGM</span></div>
        <div class="row"><span class="row-label">VAB Header (VH)</span><span class="row-value" id="cardVh">0x00130</span></div>
        <div class="row"><span class="row-label">VAB Body (VB)</span><span class="row-value" id="cardVb">0x01354</span></div>
        <div class="row"><span class="row-label">Sample Bank</span><span class="row-value" id="cardVab">128 Programs (v7)</span></div>
        <div class="row"><span class="row-label">Sample Data</span><span class="row-value" id="cardSampleSize">192.8 KB</span></div>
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
    <div class="controls-row">
      <button class="ctrl-btn" onclick="send('playPrev')" title="Previous Track (Cmd+Left)">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor"><path d="M6 6h2v12H6zm3.5 6l8.5 6V6z"/></svg>
      </button>
      <button type="button" class="play-btn-circle" onclick="send('togglePlayPause')" title="Play / Pause (Space)" aria-label="Play now-playing track">
        <svg id="circlePlayIcon" width="13" height="13" viewBox="0 0 24 24" fill="currentColor"><path d="M8 5v14l11-7z"/></svg>
      </button>
      <button class="ctrl-btn" onclick="send('stopPlayback')" title="Stop">
        <svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor"><path d="M6 6h12v12H6z"/></svg>
      </button>
      <button class="ctrl-btn" onclick="send('playNext')" title="Next Track (Cmd+Right)">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="currentColor"><path d="M6 18l8.5-6L6 6v12zM16 6v12h2V6h-2z"/></svg>
      </button>
    </div>

    <div class="scrubber-container">
      <span class="time-text" id="timeCurrent">0:00</span>
      <div class="scrubber-wrap">
        <div class="scrubber-loop-region" id="scrubberLoopRegion"></div>
        <input type="range" class="slider-bar" id="scrubber" min="0" max="100" step="any" value="0"
               oninput="onScrubInput(this.value)" onchange="onScrubCommit(this.value)">
      </div>
      <span class="time-text right" id="timeDuration">0:00</span>
    </div>
  </div>

  <div class="player-right">
    <button class="chip-toggle" id="btnLoop" onclick="toggleLoop()" title="Toggle Loop (L)" aria-pressed="false">Loop</button>
    <button class="chip-toggle" id="btnDeClick" onclick="toggleDeClick()" title="Preview only: smooth up to 4 ms at each loop seam. Exports stay unchanged." aria-pressed="false">De-click</button>
    <button class="chip-toggle active" id="btnReverb" onclick="toggleReverb()" title="Toggle Reverb (R)">Reverb</button>
    <input type="range" class="volume-slider-bar" min="0" max="100" value="80"
           oninput="send('setVolume', { volume: this.value / 100.0 })" title="Volume">
  </div>
</footer>

<!-- AUDIO SOURCE SELECTOR MODAL -->
<div class="modal-backdrop" id="sourceModal" onclick="handleModalBackdropClick(event)">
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
let tracks = [];
let selectedTrack = null;
let currentTrack = null;
let isPlaying = false;
let isLoading = false;
let isSeeking = false;
let currentMode = 'bgm';
let loopEnabled = false;
let deClickEnabled = false;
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

// Classic Hi-Fi Stereo EQ & Oscilloscope Engine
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
let vizDirty = true;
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
      mode === 'eq' ? 'Visualizer: 32-Band VFD Stereo EQ' :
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
    ctx.fillText("CH-1 (L+R) 0.5V/DIV", 8, 14);
    ctx.fillText("TIME: 1.0ms/DIV  TRIG: AUTO", w - 130, 14);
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

    // 4. Laboratory time depth scale on right margin
    ctx.setLineDash([]);
    ctx.font = "8px " + getComputedStyle(document.body).fontFamily;
    ctx.textAlign = "right";
    const timeTicks = [
      { frac: 0.14, text: "NOW" },
      { frac: 0.44, text: "-1.5s" },
      { frac: 0.74, text: "-3.0s" },
      { frac: 0.95, text: "-4.5s" }
    ];
    for (const t of timeTicks) {
      const y = Math.round(canvasHeight * t.frac);
      ctx.strokeStyle = "rgba(56, 189, 248, 0.22)";
      ctx.beginPath();
      ctx.moveTo(canvasWidth - 12, y);
      ctx.lineTo(canvasWidth - 3, y);
      ctx.stroke();
      ctx.fillStyle = "rgba(56, 189, 248, 0.65)";
      ctx.fillText(t.text, canvasWidth - 16, y + 3);
    }

    // 5. Telemetry HUD in top-left
    ctx.textAlign = "left";
    ctx.fillStyle = "rgba(56, 189, 248, 0.7)";
    ctx.fillText("FFT SPECTRAL WATERFALL • 32-BAND LOG MAPPED • 30 FPS", 8, 12);
    ctx.restore();
  }
}
drawVisualizer();

window.setLibrary = function(trackList) {
  const selectedName = selectedTrack?.name;
  tracks = trackList || [];
  selectedTrack = null;
  currentTrack = null;
  renderTrackList();
  if (tracks.length > 0) {
    selectTrack(tracks.find(t => t.name === selectedName) || tracks[0]);
    showToast(`Master Library Loaded (${tracks.length} tracks)`, 'audio');
  } else {
    setTimeout(() => { openSourceModal(); }, 350);
  }
};

// Hi-Fi Synthesis & Calibration Gauge Engine
let gaugeInterval = null;
let gaugeProgress = 0;

function startSynthesisGauge(mode, trackName) {
  const wrap = document.getElementById('synthesisGaugeWrap');
  if (!wrap) return;
  wrap.classList.add('active');

  clearInterval(gaugeInterval);
  gaugeProgress = 0;

  const stageText = document.getElementById('gaugeStageText');
  const pctBadge = document.getElementById('gaugePct');
  const meterFill = document.getElementById('gaugeMeterFill');
  const milestones = [
    document.getElementById('mile0'),
    document.getElementById('mile1'),
    document.getElementById('mile2'),
    document.getElementById('mile3'),
    document.getElementById('mile4')
  ];

  milestones.forEach((m, idx) => {
    if (m) m.classList.toggle('passed', idx === 0);
  });

  const isBGM = (mode === 'bgm');
  const stages = isBGM ? [
    { at: 18, text: 'pQES Sequence & Header Parse', m: 0 },
    { at: 42, text: 'VAB / VAG 4-Bit ADPCM Decompression', m: 1 },
    { at: 70, text: '24-Voice SPU Mixing & Pitch Scale', m: 2 },
    { at: 88, text: 'Schroeder Reverb Matrix', m: 3 }
  ] : [
    { at: 22, text: 'Capcom SAP Header & Block Scan', m: 0 },
    { at: 55, text: 'MS-ADPCM Adaptive Predictor Decoding', m: 1 },
    { at: 82, text: 'SAP Frame Assembly', m: 2 },
    { at: 92, text: 'DirectSound Master Stream Buffer Ready', m: 3 }
  ];

  gaugeInterval = setInterval(() => {
    if (gaugeProgress < 94) {
      const inc = (94 - gaugeProgress) * 0.15 + 1.2;
      gaugeProgress = Math.min(94, gaugeProgress + inc);
      if (pctBadge) pctBadge.textContent = Math.round(gaugeProgress) + '%';
      if (meterFill) meterFill.style.width = gaugeProgress + '%';

      for (const st of stages) {
        if (gaugeProgress >= st.at) {
          if (stageText) stageText.textContent = st.text;
          if (milestones[st.m]) milestones[st.m].classList.add('passed');
        }
      }
    }
  }, 40);
}

function finishSynthesisGauge(success = true) {
  clearInterval(gaugeInterval);
  const wrap = document.getElementById('synthesisGaugeWrap');
  if (!wrap) return;

  const stageText = document.getElementById('gaugeStageText');
  const pctBadge = document.getElementById('gaugePct');
  const meterFill = document.getElementById('gaugeMeterFill');
  const milestones = [
    document.getElementById('mile0'),
    document.getElementById('mile1'),
    document.getElementById('mile2'),
    document.getElementById('mile3'),
    document.getElementById('mile4')
  ];

  if (meterFill) meterFill.style.width = '100%';
  if (pctBadge) pctBadge.textContent = '100%';
  if (stageText) stageText.textContent = success ? 'RENDER READY' : 'SYNTHESIS COMPLETE';
  milestones.forEach(m => m && m.classList.add('passed'));

  setTimeout(() => {
    wrap.classList.remove('active');
  }, 750);
}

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
  const selectedIsActive = currentTrack?.name === selectedTrack?.name;
  setPlayerIcon(playBtnIcon, isLoading && selectedIsActive ? loadingIcon : isPlaying && selectedIsActive ? pauseIcon : playIcon);
  setPlayerIcon(circleIcon, isLoading ? loadingIcon : isPlaying ? pauseIcon : playIcon);
  const actionLabel = isLoading && selectedIsActive
    ? (currentMode === 'bgm' ? 'Synthesizing…' : 'Decoding…')
    : isPlaying && selectedIsActive ? 'Pause inspected track' : 'Play inspected track';
  if (playBtnText.textContent !== actionLabel) playBtnText.textContent = actionLabel;
  const jump = document.getElementById('inspectPlaying');
  jump.hidden = !currentTrack || selectedIsActive;
  if (circleBtn) {
    circleBtn.classList.toggle('playing', isPlaying);
    circleBtn.setAttribute('aria-label', isLoading ? 'Cancel pending playback' : isPlaying ? 'Pause now-playing track' : 'Play now-playing track');
  }
  if (led) led.className = 'stereo-led ' + (isLoading ? 'loading' : isPlaying ? 'playing' : 'off');
}

window.updatePlaybackState = function(state) {
  const wasLoading = isLoading;
  const wasPlaying = isPlaying;
  const previousTrackName = currentTrack?.name || '';
  isPlaying = state.isPlaying;
  isLoading = state.isLoading || false;
  currentMode = state.mode;
  if (state.trackName !== previousTrackName) {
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
  if (state.loopEnabled !== undefined) {
    loopEnabled = state.loopEnabled;
    const btnLoop = document.getElementById('btnLoop');
    if (btnLoop) {
      btnLoop.classList.toggle('active', loopEnabled);
      btnLoop.setAttribute('aria-pressed', String(loopEnabled));
      btnLoop.title = state.loopKind === 'marked' ? 'Loop game-marked section (L)' : 'Repeat whole track (L)';
    }
  }

  if (state.deClickEnabled !== undefined) {
    deClickEnabled = state.deClickEnabled;
    const button = document.getElementById('btnDeClick');
    button.classList.toggle('active', deClickEnabled);
    button.setAttribute('aria-pressed', String(deClickEnabled));
  }

  if (isLoading && !wasLoading) {
    startSynthesisGauge(currentMode, state.trackName);
  } else if (!isLoading && wasLoading) {
    finishSynthesisGauge(isPlaying);
  }

  updatePlayerControls();

  if (state.duration > 0) {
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
    updateEqUI();
  }
  if (state.eqEnabled !== undefined) {
    eqEnabled = state.eqEnabled;
    const btn = document.getElementById('eqBypassBtn');
    const ledEq = document.getElementById('eqLed');
    if (btn) {
      btn.textContent = eqEnabled ? 'ACTIVE' : 'BYPASS';
      btn.classList.toggle('bypass', !eqEnabled);
    }
    if (ledEq) {
      ledEq.classList.toggle('bypass', !eqEnabled);
    }
  }

  document.getElementById('nowStatus').textContent = state.playbackStatus;
  document.getElementById('btnModeBgm').classList.toggle('active', currentMode === 'bgm');
  document.getElementById('btnModeSap').classList.toggle('active', currentMode === 'sap');
  document.getElementById('pipelineLabel').textContent = currentMode === 'bgm'
    ? '44.1 kHz • SPU ADPCM Synthesis'
    : 'SAP • MS-ADPCM Stream';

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
      if (playBox) {
        if (isThisLoading) {
          playBox.innerHTML = `
            <span class="track-num">${trackText(el.dataset.code || '--')}</span>
            <button type="button" class="track-item-btn" tabindex="-1">
              <svg class="spin" viewBox="0 0 24 24"><path d="M12 4V2A10 10 0 0 0 2 12h2a8 8 0 0 1 8-8z"/></svg>
            </button>
          `;
        } else if (isThisPlaying) {
          playBox.innerHTML = `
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
          playBox.innerHTML = `
            <span class="track-num">${trackText(el.dataset.code || '--')}</span>
            <button type="button" class="track-item-btn" tabindex="-1" title="Play">
              <svg viewBox="0 0 24 24"><path d="M8 5v14l11-7z"/></svg>
            </button>
          `;
        }
      }
    }
  });
};

window.setBGMInfo = function(info) {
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

  // Flash card values with cyan glow on container update
  document.querySelectorAll('.row-value').forEach(el => {
    el.classList.remove('flash');
    void el.offsetWidth;
    el.classList.add('flash');
  });
};

function trackText(value) {
  return String(value ?? '').replace(/[&<>"']/g, char => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
  })[char]);
}

function renderTrackList() {
  const container = document.getElementById('trackList');
  container.innerHTML = '';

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
    return;
  }

  const query = document.getElementById('searchInput').value.trim().toLowerCase();

  const filtered = tracks.filter(t => {
    const loc = (t.location || '').toLowerCase();
    const name = (t.name || '').toLowerCase();
    const title = (t.title || '').toLowerCase();
    if (currentCategory === 'main' && !t.isMain) return false;
    if (currentCategory === 'sub' && t.isMain) return false;
    if (currentCategory === 'rpd' && !loc.includes('r.p.d.')) return false;
    if (currentCategory === 'lab' && !loc.includes('lab')) return false;
    if (!query) return true;
    return name.includes(query) || title.includes(query) || loc.includes(query);
  });

  filtered.forEach(t => {
    const isThisPlaying = isPlaying && currentTrack && currentTrack.name === t.name;
    const isThisLoading = isLoading && currentTrack && currentTrack.name === t.name;

    const row = document.createElement('div');
    row.className = `track-row ${selectedTrack && selectedTrack.name === t.name ? 'selected' : ''} ${isThisPlaying ? 'playing' : ''} ${isThisLoading ? 'loading' : ''}`;
    row.dataset.name = t.name;
    row.dataset.code = t.trackNumber;
    row.onclick = (e) => {
      if (e.target.closest('.track-play-box')) return;
      selectTrack(t);
    };
    row.ondblclick = () => { selectTrack(t); playTrack(t); };

    let playBoxInner = '';
    if (isThisLoading) {
      playBoxInner = `
        <span class="track-num">${trackText(t.trackNumber)}</span>
        <button type="button" class="track-item-btn" tabindex="-1">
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
        <span class="track-num">${trackText(t.trackNumber)}</span>
        <button type="button" class="track-item-btn" tabindex="-1" title="Play ${trackText(t.title)}">
          <svg viewBox="0 0 24 24"><path d="M8 5v14l11-7z"/></svg>
        </button>
      `;
    }

    row.innerHTML = `
      <div class="track-play-box" title="Play ${trackText(t.title)}">
        ${playBoxInner}
      </div>
      <div class="track-meta">
        <div class="track-name">${trackText(t.title)}</div>
        <div class="track-info-sub">
          <span>${trackText(t.name)}.BGM</span>
          <span>•</span>
          <span>${(t.size / 1024).toFixed(0)} KB</span>
          ${t.hasSAP ? '<span class="sap-badge">SAP</span>' : ''}
        </div>
      </div>
    `;
    row.querySelector('.track-play-box').addEventListener('click', event => onItemPlayClick(event, t.name));
    container.appendChild(row);
  });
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
  toast.innerHTML = `${iconSvg}<span>${message}</span>`;
  container.appendChild(toast);

  setTimeout(() => {
    toast.classList.add('toast-out');
    setTimeout(() => toast.remove(), 250);
  }, 2500);
}

function setMode(mode) {
  currentMode = mode;
  document.getElementById('btnModeBgm').classList.toggle('active', mode === 'bgm');
  document.getElementById('btnModeSap').classList.toggle('active', mode === 'sap');
  document.getElementById('cardPipeline').textContent = mode === 'bgm' ? 'SPU Sequence Synthesis' : 'MS-ADPCM Stream';
  document.getElementById('cardFormat').textContent = mode === 'bgm' ? '44.1 kHz • 16-Bit Stereo' : 'Source-dependent • 16-Bit PCM';
  document.getElementById('cardTuning').textContent = mode === 'bgm' ? '+1.0 semitone offset' : 'No synthesis pitch offset';
  send('setMode', { mode });
  showToast(mode === 'bgm' ? 'Switched to SPU ADPCM Synthesis (44.1 kHz)' : 'Switched to SAP recording', 'audio');
}

function toggleLoop() {
  loopEnabled = !loopEnabled;
  document.getElementById('btnLoop').classList.toggle('active', loopEnabled);
  send('setLoop', { enabled: loopEnabled });
  showToast(loopEnabled ? 'Loop repeat on' : 'Loop repeat off', 'audio');
}

function toggleDeClick() {
  deClickEnabled = !deClickEnabled;
  const button = document.getElementById('btnDeClick');
  button.classList.toggle('active', deClickEnabled);
  button.setAttribute('aria-pressed', String(deClickEnabled));
  send('setDeClick', { enabled: deClickEnabled });
  showToast(deClickEnabled ? 'Preview de-click on · exports unchanged' : 'Preview de-click off', 'audio');
}

function toggleReverb() {
  reverbEnabled = !reverbEnabled;
  document.getElementById('btnReverb').classList.toggle('active', reverbEnabled);
  document.getElementById('cardReverb').textContent = reverbEnabled ? 'Schroeder Stereo Matrix' : 'Bypassed (Dry)';
  send('setReverb', { enabled: reverbEnabled });
  showToast(reverbEnabled ? 'Schroeder Stereo Reverb: Enabled' : 'Reverb Matrix: Bypassed (Dry)', 'audio');
}

function exportCurrent() {
  if (selectedTrack) {
    showToast(`Exporting vanilla ${selectedTrack.name} to FLAC -8...`, 'flac');
    send('exportFlac', { name: selectedTrack.name, mode: currentMode });
  }
}

function onItemPlayClick(event, trackName) {
  if (event) {
    event.stopPropagation();
    event.preventDefault();
  }
  const track = tracks.find(t => t.name === trackName);
  if (!track) return;
  selectTrack(track);

  if (isPlaying && currentTrack && currentTrack.name === trackName) {
    send('togglePlayPause');
  } else {
    playTrack(track);
  }
}

function selectTrack(track) {
  selectedTrack = track;
  document.querySelectorAll('.track-row').forEach(el => {
    el.classList.toggle('selected', el.dataset.name === track.name);
  });

  document.getElementById('trackTypeTag').textContent = `${track.isMain ? 'MAIN STORY' : 'CUTSCENE CUE'} • ${track.name}`;
  document.getElementById('trackTitle').textContent = track.title;
  document.getElementById('trackLoc').textContent = track.location;
  document.getElementById('trackNotes').textContent = track.notes;
  updatePlayerControls();
  send('inspectTrack', { name: track.name });
}

function inspectPlayingTrack() {
  if (currentTrack) selectTrack(currentTrack);
}

function playTrack(track) {
  startSynthesisGauge(currentMode, track.name);
  send('play', { name: track.name, mode: currentMode, reverb: reverbEnabled, loop: loopEnabled });
}

function togglePlaySelected() {
  if (isPlaying && currentTrack && currentTrack.name === selectedTrack?.name) {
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

    if (loopEnabled && loopEndSec > 0.5 && cur >= loopEndSec) {
      const span = Math.max(0.1, loopEndSec - loopStartSec);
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
    if (badge) {
      badge.textContent = (val > 0 ? `+${val.toFixed(1)}` : val.toFixed(1)) + ' dB';
    }
    if (col) {
      col.classList.toggle('boosted', val > 0.5);
      col.classList.toggle('cut', val < -0.5);
    }
  }
}

function applyEqPreset(name, btn) {
  const preset = EQ_PRESETS[name];
  if (!preset) return;
  eqGains = [...preset];
  document.querySelectorAll('.eq-preset-chip').forEach(c => c.classList.remove('active'));
  if (btn) btn.classList.add('active');
  updateEqUI();
  send('setEQ', { gains: eqGains, enabled: eqEnabled });
  showToast(`EQ Preset: ${name.toUpperCase()}`, 'audio');
}

function resetEq() {
  applyEqPreset('flat', document.querySelector('.eq-preset-chip'));
}

function toggleEqBypass() {
  eqEnabled = !eqEnabled;
  const btn = document.getElementById('eqBypassBtn');
  const led = document.getElementById('eqLed');
  if (btn) {
    btn.textContent = eqEnabled ? 'ACTIVE' : 'BYPASS';
    btn.classList.toggle('bypass', !eqEnabled);
  }
  if (led) {
    led.classList.toggle('bypass', !eqEnabled);
  }
  send('setEQ', { gains: eqGains, enabled: eqEnabled });
  showToast(eqEnabled ? '10-Band Graphic EQ: Active' : '10-Band Graphic EQ: Bypassed', 'audio');
}

function setCategory(cat, btn) {
  currentCategory = cat;
  document.querySelectorAll('.cat-btn').forEach(b => b.classList.remove('active'));
  btn.classList.add('active');
  renderTrackList();
}

function formatTime(s) {
  const m = Math.floor(s / 60);
  const sec = Math.floor(s % 60);
  return `${m}:${sec.toString().padStart(2, '0')}`;
}

document.getElementById('searchInput').addEventListener('input', renderTrackList);

window.addEventListener('keydown', (e) => {
  if (e.target.matches('input, button, select, textarea, [contenteditable]') && e.code !== 'Escape') return;
  if (e.code === 'Escape') { e.preventDefault(); closeSourceModal(); }
  if (e.code === 'Space') { e.preventDefault(); send('togglePlayPause'); }
  if (e.code === 'KeyL') { e.preventDefault(); toggleLoop(); }
  if (e.code === 'KeyR') { e.preventDefault(); toggleReverb(); }
  if (e.code === 'KeyE') { e.preventDefault(); exportCurrent(); }
  if (e.code === 'ArrowLeft' && e.metaKey) { e.preventDefault(); send('playPrev'); }
  if (e.code === 'ArrowRight' && e.metaKey) { e.preventDefault(); send('playNext'); }
});

// --- Source Modal & Redump Positive ID Engine ---
function openSourceModal() {
  const modal = document.getElementById('sourceModal');
  if (modal) modal.classList.add('active');
  send('openSourceModal');
}

function closeSourceModal() {
  const modal = document.getElementById('sourceModal');
  if (modal) modal.classList.remove('active');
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
</body>
</html>
"""#
    }
}
