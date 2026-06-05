console.log("MX4 Background Worker Loaded");

chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
    if (message.type === "TRIGGER_HAPTIC") {
        chrome.storage.local.get({ port: 3000 }, (items) => {
            const port = (Number.isInteger(items.port) && items.port >= 1024 && items.port <= 65535) ? items.port : 3000;
            fetch(`http://localhost:${port}/haptic`, {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json'
                },
                body: JSON.stringify({
                    channel: message.channel || 1,
                    pattern: message.pattern || "single"
                })
            })
                .then(res => {
                    if (!res.ok) {
                        console.error("Bridge error:", res.status);
                    }
                })
                .catch(err => {
                    console.error("Bridge connection failed:", err);
                });
        });

        sendResponse({ status: "sent" });
    }
    return true;
});
