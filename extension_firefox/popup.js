// Default settings
const enableExtension = document.getElementById('enableExtension');
const hoverPattern = document.getElementById('hoverPattern');
const clickPattern = document.getElementById('clickPattern');
const portInput = document.getElementById('portInput');
const connectionStatus = document.getElementById('connectionStatus');
const statusDot = document.querySelector('.dot');

let serverPort = 3000;

const validatePort = (n) => (Number.isInteger(n) && n >= 1024 && n <= 65535) ? n : 3000;

// Check Connection to Native App
const checkConnection = () => {
  fetch(`http://localhost:${serverPort}`)
    .then(res => {
      if (res.ok) {
        connectionStatus.textContent = "Connected";
        connectionStatus.style.color = "#4CAF50";
        statusDot.style.backgroundColor = "#4CAF50";
        statusDot.style.boxShadow = "0 0 5px #4CAF50";
      } else {
        throw new Error("Server error");
      }
    })
    .catch(err => {
      console.log("Connection failed", err);
      connectionStatus.textContent = "Disconnected (App Closed?)";
      connectionStatus.style.color = "#FF5252";
      statusDot.style.backgroundColor = "#FF5252";
      statusDot.style.boxShadow = "0 0 5px #FF5252";
    });
};

// Load saved settings, then probe connection
chrome.storage.local.get({
  enableExtension: true,
  hoverPattern: "single",
  clickPattern: "single",
  port: 3000
}, (items) => {
  enableExtension.checked = items.enableExtension;
  hoverPattern.value = items.hoverPattern;
  clickPattern.value = items.clickPattern;
  serverPort = validatePort(items.port);
  portInput.value = serverPort;
  checkConnection();
});

// Save settings when changed
const saveSettings = () => {
  chrome.storage.local.set({
    enableExtension: enableExtension.checked,
    hoverPattern: hoverPattern.value,
    clickPattern: clickPattern.value,
    port: serverPort
  });
};

enableExtension.addEventListener('change', saveSettings);
hoverPattern.addEventListener('change', saveSettings);
clickPattern.addEventListener('change', saveSettings);

portInput.addEventListener('change', () => {
  const parsed = parseInt(portInput.value, 10);
  serverPort = validatePort(parsed);
  portInput.value = serverPort;
  saveSettings();
  checkConnection();
});

// Test Buttons Logic
document.getElementById('testHover').addEventListener('click', () => {
  const pattern = hoverPattern.value;
  if (pattern === 'none') return;

  chrome.runtime.sendMessage({
    type: "TRIGGER_HAPTIC",
    channel: 1,
    pattern: pattern
  });
});

document.getElementById('testClick').addEventListener('click', () => {
  const pattern = clickPattern.value;
  if (pattern === 'none') return;

  chrome.runtime.sendMessage({
    type: "TRIGGER_HAPTIC",
    channel: 1,
    pattern: pattern
  });
});
