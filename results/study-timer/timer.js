"use strict";

const panel = document.querySelector(".timer-panel");
const dial = document.querySelector("#dial");
const time = document.querySelector("#time");
const duration = document.querySelector("#duration");
const status = document.querySelector("#status");
const start = document.querySelector("#start");
const startLabel = document.querySelector("#start-label");
const pause = document.querySelector("#pause");
const reset = document.querySelector("#reset");
const presets = document.querySelectorAll("[data-seconds]");
const form = document.querySelector("#custom-form");
const minutesInput = document.querySelector("#minutes");
const secondsInput = document.querySelector("#seconds");
const formError = document.querySelector("#custom-error");
const themeButton = document.querySelector("#theme-button");
const themeLabel = document.querySelector("#theme-label");
const themeIcon = document.querySelector(".theme-icon");

const millisecondsPerSecond = 1000;
const warningThreshold = 60 * millisecondsPerSecond;
const themeKey = "ai-study-timer-theme";
let total = 420 * millisecondsPerSecond;
let remaining = total;
let phase = "ready";
let deadline = 0;
let intervalId;
let audioContext;
let alarm;

function render() {
  const secondsLeft = Math.ceil(remaining / millisecondsPerSecond);
  const minutes = Math.floor(secondsLeft / 60);
  const seconds = secondsLeft % 60;
  const readout = `${String(minutes).padStart(2, "0")}:${String(seconds).padStart(2, "0")}`;
  if (time.textContent !== readout) {
    time.textContent = readout;
    time.setAttribute("aria-label", `${minutes}분 ${seconds}초 남음`);
  }
  dial.style.setProperty("--progress", `${(remaining / total) * 100}%`);

  const warning = (phase === "running" || phase === "paused") && remaining <= warningThreshold;
  const messages = {
    ready: "발표 대기",
    running: warning ? "종료 1분 이내" : "발표 중",
    paused: warning ? "일시 정지 · 1분 이내" : "일시 정지",
    ended: "시간 종료",
  };
  panel.dataset.phase = warning ? "warning" : phase;
  if (status.textContent !== messages[phase]) status.textContent = messages[phase];
  start.disabled = phase === "running";
  pause.disabled = phase !== "running";
  reset.disabled = phase === "ready";
  startLabel.textContent = phase === "paused" ? "계속" : phase === "ended" ? "다시 시작" : "시작";
}

function stopUpdates() {
  clearInterval(intervalId);
  intervalId = undefined;
}

function tick() {
  if (phase !== "running") return;
  remaining = Math.max(0, deadline - Date.now());
  if (remaining === 0) {
    phase = "ended";
    stopUpdates();
    playAlarm();
  }
  render();
}

function prepareAudio() {
  const Audio = window.AudioContext || window.webkitAudioContext;
  if (!Audio) return;
  try {
    audioContext ??= new Audio();
    if (audioContext.state !== "running") audioContext.resume().catch(() => {});
  } catch {
    // The visual end state is also available when audio cannot be initialized.
  }
}

function stopAlarm() {
  if (!alarm) return;
  alarm.stop();
  alarm = undefined;
}

function playAlarm() {
  if (audioContext?.state !== "running") return;
  const oscillator = audioContext.createOscillator();
  const volume = audioContext.createGain();
  const audioStart = audioContext.currentTime;
  oscillator.connect(volume).connect(audioContext.destination);
  [660, 830, 990].forEach((frequency, index) => {
    const noteStart = audioStart + index * 0.25;
    oscillator.frequency.setValueAtTime(frequency, noteStart);
    volume.gain.setValueAtTime(0, noteStart);
    volume.gain.linearRampToValueAtTime(0.22, noteStart + 0.018);
    volume.gain.linearRampToValueAtTime(0, noteStart + 0.19);
  });
  oscillator.onended = () => {
    oscillator.disconnect();
    volume.disconnect();
    if (alarm === oscillator) alarm = undefined;
  };
  alarm = oscillator;
  oscillator.start(audioStart);
  oscillator.stop(audioStart + 0.72);
}

function resetTimer() {
  stopUpdates();
  stopAlarm();
  remaining = total;
  phase = "ready";
  render();
}

function setDuration(seconds, selectedPreset) {
  total = seconds * millisecondsPerSecond;
  const minutes = Math.floor(seconds / 60);
  const remainder = seconds % 60;
  minutesInput.value = minutes;
  secondsInput.value = remainder;
  duration.textContent = `설정 시간 ${minutes && remainder ? `${minutes}분 ${remainder}초` : minutes ? `${minutes}분` : `${remainder}초`}`;
  for (const preset of presets) preset.setAttribute("aria-pressed", String(preset === selectedPreset));
  clearFormError();
  resetTimer();
}

function clearFormError() {
  formError.textContent = "";
  minutesInput.removeAttribute("aria-invalid");
  secondsInput.removeAttribute("aria-invalid");
}

function showFormError(input, message) {
  input.setAttribute("aria-invalid", "true");
  formError.textContent = message;
  input.focus();
}

start.addEventListener("click", () => {
  if (phase === "running") return;
  stopAlarm();
  prepareAudio();
  if (phase === "ended") remaining = total;
  deadline = Date.now() + remaining;
  phase = "running";
  intervalId = setInterval(tick, 100);
  render();
  if (document.activeElement === start || document.activeElement === document.body) pause.focus();
});

pause.addEventListener("click", () => {
  tick();
  if (phase !== "running") return;
  stopUpdates();
  phase = "paused";
  render();
  if (document.activeElement === pause || document.activeElement === document.body) start.focus();
});

reset.addEventListener("click", () => {
  resetTimer();
  if (document.activeElement === reset || document.activeElement === document.body) start.focus();
});

document.addEventListener("visibilitychange", tick);
window.addEventListener("pageshow", tick);

for (const preset of presets) {
  preset.addEventListener("click", () => setDuration(Number(preset.dataset.seconds), preset));
}

form.addEventListener("input", clearFormError);
form.addEventListener("submit", (event) => {
  event.preventDefault();
  clearFormError();
  const minutes = Number(minutesInput.value);
  const seconds = Number(secondsInput.value);
  if (!minutesInput.validity.valid || !Number.isInteger(minutes)) {
    showFormError(minutesInput, "분은 0~99 사이의 정수로 입력하세요.");
    return;
  }
  if (!secondsInput.validity.valid || !Number.isInteger(seconds)) {
    showFormError(secondsInput, "초는 0~59 사이의 정수로 입력하세요.");
    return;
  }
  if (minutes === 0 && seconds === 0) {
    showFormError(secondsInput, "1초 이상으로 설정하세요.");
    return;
  }
  setDuration(minutes * 60 + seconds);
});

const systemTheme = window.matchMedia("(prefers-color-scheme: dark)");
let chosenTheme;
try {
  const savedTheme = localStorage.getItem(themeKey);
  if (savedTheme === "dark" || savedTheme === "light") chosenTheme = savedTheme;
} catch {
  // Keep the theme switch available even if this file cannot access storage.
}

function renderTheme() {
  const theme = chosenTheme ?? (systemTheme.matches ? "dark" : "light");
  document.documentElement.dataset.theme = theme;
  themeLabel.textContent = theme === "dark" ? "라이트 모드" : "다크 모드";
  themeIcon.textContent = theme === "dark" ? "☀" : "☾";
}

themeButton.addEventListener("click", () => {
  chosenTheme = document.documentElement.dataset.theme === "dark" ? "light" : "dark";
  renderTheme();
  try {
    localStorage.setItem(themeKey, chosenTheme);
  } catch {
    // The theme still applies for the current page.
  }
});
systemTheme.addEventListener("change", renderTheme);
renderTheme();
render();
