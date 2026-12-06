const timer = new QTimer();
timer.interval = 60;
timer.singleShot = true;

let targetWindow = null;

console.info("fix-global-menu: loaded");

timer.timeout.connect(() => {
    console.info("fix-global-menu: timer fired, active=" + (workspace.activeWindow ? workspace.activeWindow.caption : "none"));
    if (targetWindow && workspace.activeWindow === targetWindow) {
        workspace.activeWindow = null;
        workspace.activeWindow = targetWindow;
        console.info("fix-global-menu: toggled focus on " + targetWindow.caption);
    }
    targetWindow = null;
});

workspace.windowRemoved.connect((window) => {
    // Only trigger when a dialog, utility window, or popup closes
    if (window.dialog || window.modal || window.utility || window.popupWindow) {
        const current = workspace.activeWindow;
        console.info(
            "fix-global-menu: removed=" + (window ? window.caption : "none") +
            " dialog=" + window.dialog +
            " modal=" + window.modal +
            " utility=" + window.utility +
            " popup=" + window.popupWindow +
            " activeNormal=" + (current ? current.normalWindow : "false")
        );
        if (current && current.normalWindow) {
            targetWindow = current;
            timer.start();
        }
    }
});










/*const timer = Qt.createQmlObject("import QtQuick 2.0; Timer {}", workspace);
timer.interval = 60;
timer.repeat = false;

let targetWindow = null;

timer.triggered.connect(() => {
    if (targetWindow && workspace.activeWindow === targetWindow) {
        workspace.activeWindow = null;
        workspace.activeWindow = targetWindow;
    }
    targetWindow = null;
});

workspace.windowRemoved.connect((window) => {
    // Only trigger when a dialog, utility window, or popup closes
    if (window.dialog || window.modal || window.utility || window.popupWindow) {
        const current = workspace.activeWindow;
        if (current && current.normalWindow) {
            targetWindow = current;
            timer.restart();
        }
    }
});*/
