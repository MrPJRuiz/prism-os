import QtQuick
import QtMultimedia

SaverBase {
    id: saver
    clip: true

    Rectangle {
        anchors.fill: parent
        color: "#03040a"
    }

    // Keep the first frame visible for inactive tiles and during decoder startup.
    Image {
        anchors.fill: parent
        source: "file:///usr/share/prismos/screensavers/MidnightRefraction.jpg"
        sourceSize.width: saver.small ? 416 : 1672
        fillMode: Image.PreserveAspectFit
    }

    // Release the decoder when the display sleeps or the preview stops.
    Loader {
        anchors.fill: parent
        // Qt's software scene graph only shows the poster.
        active: saver.playing && GraphicsInfo.api !== GraphicsInfo.Software
        sourceComponent: VideoOutput {
            id: output
            fillMode: VideoOutput.PreserveAspectFit

            MediaPlayer {
                source: saver.small ? "file:///usr/share/prismos/screensavers/MidnightPreview.mp4"
                                    : "file:///usr/share/prismos/screensavers/MidnightRefraction.mp4"
                videoOutput: output
                loops: MediaPlayer.Infinite
                Component.onCompleted: play()
            }
        }
    }
}
