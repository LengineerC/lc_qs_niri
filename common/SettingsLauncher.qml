import QtQuick
import Quickshell
pragma Singleton

Singleton {
    signal openRequested()
    signal powerRequested()
    signal sectionRequested(string section)
    signal closeRequested()
    signal toggleRequested()

    function open() {
        openRequested();
    }

    function openPower() {
        powerRequested();
    }

    function close() {
        closeRequested();
    }

    function toggle() {
        toggleRequested();
    }

}
