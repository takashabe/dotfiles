import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginComponent {
    id: root

    // DMS の PATH には ~/bin が入らないので絶対パスで呼ぶ
    readonly property string command: Quickshell.env("HOME") + "/bin/claude-agents"

    property var sessions: []
    readonly property int unreadCount: sessions.filter(s => s.unread).length
    readonly property int busyCount: sessions.filter(s => s.busy).length
    property real now: Date.now()
    // model を差し替えると ListView がスクロール位置を失うので、出力が変わったときだけ差し替える
    property string lastListOutput: ""

    function refresh() {
        root.now = Date.now();
        if (!listProc.running)
            listProc.running = true;
    }

    function run(args) {
        Quickshell.execDetached([root.command].concat(args));
        // ack の書き込みを待たずに読むと未読が一瞬残るので、少し遅らせる
        refreshSoon.restart();
    }

    function ageText(updatedAt) {
        const minutes = Math.floor((root.now - updatedAt) / 60000);
        if (minutes < 1)
            return "今";
        if (minutes < 60)
            return minutes + "分前";
        if (minutes < 1440)
            return Math.floor(minutes / 60) + "時間前";
        return Math.floor(minutes / 1440) + "日前";
    }

    function surfaceIcon(surface) {
        return surface === "desktop" ? "desktop_windows" : "terminal";
    }

    Process {
        id: listProc
        command: [root.command, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === root.lastListOutput)
                    return;
                try {
                    root.sessions = JSON.parse(text);
                    root.lastListOutput = text;
                } catch (e) {
                    console.warn("claudeAgents: failed to parse list output:", e);
                }
            }
        }
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        id: refreshSoon
        interval: 300
        onTriggered: root.refresh()
    }

    pillRightClickAction: () => root.run(["ack", "--all"])

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS

            DIcon {
                name: "smart_toy"
                size: root.iconSize
                color: root.unreadCount > 0 ? Theme.warning : Theme.surfaceVariantText
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                visible: root.unreadCount > 0
                text: root.unreadCount
                color: Theme.warning
                font.pixelSize: root.textSize
                anchors.verticalCenter: parent.verticalCenter
            }

            DIcon {
                visible: root.busyCount > 0
                name: "progress_activity"
                size: root.iconSize
                color: Theme.surfaceVariantText
                anchors.verticalCenter: parent.verticalCenter
            }

            StyledText {
                visible: root.busyCount > 0
                text: root.busyCount
                color: Theme.surfaceVariantText
                font.pixelSize: root.textSize
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXS

            DIcon {
                name: "smart_toy"
                size: root.iconSize
                color: root.unreadCount > 0 ? Theme.warning : Theme.surfaceVariantText
                anchors.horizontalCenter: parent.horizontalCenter
            }

            StyledText {
                visible: root.unreadCount > 0
                text: root.unreadCount
                color: Theme.warning
                font.pixelSize: root.textSize
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    popoutWidth: 440
    popoutHeight: 520

    popoutContent: Component {
        PopoutComponent {
            id: popout

            headerText: "Claude Agents"
            detailsText: "未読 " + root.unreadCount + " · 実行中 " + root.busyCount + "　右クリックで全て既読"

            Item {
                width: parent.width
                implicitHeight: root.popoutHeight - popout.headerHeight - popout.detailsHeight - Theme.spacingXL

                ListView {
                    anchors.fill: parent
                    clip: true
                    spacing: Theme.spacingXS
                    model: root.sessions

                    delegate: StyledRect {
                        required property var modelData

                        width: ListView.view.width
                        height: 56
                        radius: Theme.cornerRadius
                        color: rowMouse.containsMouse ? Theme.chipSurface : Theme.cardSurface

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingM
                            anchors.rightMargin: Theme.spacingM
                            spacing: Theme.spacingM

                            DIcon {
                                name: root.surfaceIcon(modelData.surface)
                                size: Theme.iconSize
                                color: modelData.unread ? Theme.warning : (modelData.busy ? Theme.primary : Theme.surfaceVariantText)
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Column {
                                width: parent.width - Theme.iconSize - Theme.spacingM
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                StyledText {
                                    width: parent.width
                                    text: modelData.name
                                    elide: Text.ElideRight
                                    color: Theme.surfaceText
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: modelData.unread ? Font.Bold : Font.Normal
                                }

                                StyledText {
                                    width: parent.width
                                    text: modelData.surface + " · " + (modelData.busy ? "実行中" : (modelData.unread ? "返事待ち" : "既読")) + " · " + root.ageText(modelData.updatedAt)
                                    elide: Text.ElideRight
                                    color: Theme.surfaceVariantText
                                    font.pixelSize: Theme.fontSizeSmall
                                }
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.run(["jump", String(modelData.pid)]);
                                popout.closePopout();
                            }
                        }
                    }
                }
            }
        }
    }
}
