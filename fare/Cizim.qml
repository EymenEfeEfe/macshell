import QtQuick
import QtQuick.Shapes

// The mouse from above. The shell is painted once with its holes cut out; the light is a separate layer
// under it, so changing colors costs nothing.
Item {
    id: root
    property list<color> colors: ["red", "lime", "blue"] // top, middle, bottom
    property real light: 1
    readonly property real k: height / 360
    width: 200 * k

    // Light that falls around the mouse.
    Repeater {
        model: 3
        Shape {
            id: halo
            required property int index
            readonly property real r: 215 * root.k
            x: root.width / 2 - r
            y: [95, 205, 300][index] * root.k - r
            width: 2 * r; height: 2 * r
            opacity: root.light
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: halo.r; centerY: halo.r; centerRadius: halo.r
                    focalX: centerX; focalY: centerY
                    GradientStop { position: 0; color: Qt.alpha(root.colors[halo.index], 0.34) }
                    GradientStop { position: 0.45; color: Qt.alpha(root.colors[halo.index], 0.13) }
                    GradientStop { position: 1; color: Qt.alpha(root.colors[halo.index], 0) }
                }
                PathRectangle { width: 2 * halo.r; height: 2 * halo.r }
            }
        }
    }
    // What shows through the holes: the dark inside, and the light strip on it.
    Rectangle {
        x: 26 * root.k; y: 112 * root.k
        width: 148 * root.k; height: 226 * root.k
        radius: 50 * root.k
        color: "#0b0b0c"
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            opacity: root.light
            gradient: Gradient {
                GradientStop { position: 0.05; color: root.colors[0] }
                GradientStop { position: 0.5; color: root.colors[1] }
                GradientStop { position: 0.95; color: root.colors[2] }
            }
        }
    }
    Canvas {
        anchors.centerIn: parent
        width: root.width + 60 * root.k
        height: root.height + 60 * root.k
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function shell(c: var): void {
            c.beginPath();
            c.moveTo(100, 2);
            c.bezierCurveTo(146, 2, 176, 16, 182, 66);
            c.bezierCurveTo(187, 108, 175, 146, 177, 186);
            c.bezierCurveTo(179, 232, 193, 256, 188, 294);
            c.bezierCurveTo(181, 338, 146, 358, 100, 358);
            c.bezierCurveTo(54, 358, 19, 338, 12, 294);
            c.bezierCurveTo(7, 256, 21, 232, 23, 186);
            c.bezierCurveTo(25, 146, 13, 108, 18, 66);
            c.bezierCurveTo(24, 16, 54, 2, 100, 2);
            c.closePath();
        }
        function pill(c: var, x: real, y: real, w: real, h: real, r: real): void {
            c.beginPath();
            c.roundedRect(x, y, w, h, r, r);
            c.closePath();
        }
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.scale(root.k, root.k);
            c.translate(30, 30);

            // shadow, then the shell
            c.save();
            c.shadowColor = "rgba(0,0,0,0.65)";
            c.shadowBlur = 26 * root.k;
            c.shadowOffsetY = 10 * root.k;
            shell(c);
            c.fillStyle = "#2b2819";
            c.fill();
            c.restore();

            let g = c.createLinearGradient(12, 0, 188, 0);
            g.addColorStop(0, "#4b4223");
            g.addColorStop(0.16, "#8d7c40");
            g.addColorStop(0.5, "#a59250");
            g.addColorStop(0.84, "#8a793e");
            g.addColorStop(1, "#453c20");
            shell(c); c.fillStyle = g; c.fill();
            g = c.createLinearGradient(0, 0, 0, 360);
            g.addColorStop(0, "rgba(255,244,200,0.26)");
            g.addColorStop(0.24, "rgba(255,244,200,0.05)");
            g.addColorStop(0.52, "rgba(20,24,10,0.30)");
            g.addColorStop(1, "rgba(10,12,6,0.72)");
            shell(c); c.fillStyle = g; c.fill();

            // dragon scales, strongest at the front
            c.save();
            shell(c); c.clip();
            for (let row = 0; row < 17; row++) {
                const y = 4 + row * 10.5;
                c.strokeStyle = "rgba(44,34,10," + (0.42 * (1 - row / 18)).toFixed(3) + ")";
                c.lineWidth = 1.1;
                for (let x = (row % 2) * 9 - 6; x < 210; x += 18) {
                    c.beginPath();
                    c.arc(x, y, 9, 0.12 * Math.PI, 0.88 * Math.PI);
                    c.stroke();
                }
            }
            c.restore();

            // darker sides with the two thumb buttons
            c.save();
            shell(c); c.clip();
            c.fillStyle = "rgba(18,17,12,0.88)";
            c.beginPath(); c.moveTo(0, 112); c.bezierCurveTo(33, 130, 35, 210, 26, 262); c.lineTo(0, 300); c.closePath(); c.fill();
            c.beginPath(); c.moveTo(200, 112); c.bezierCurveTo(167, 130, 165, 210, 174, 262); c.lineTo(200, 300); c.closePath(); c.fill();
            c.fillStyle = "#5e5330";
            pill(c, 17, 133, 9, 31, 4.5); c.fill();
            pill(c, 17, 169, 9, 31, 4.5); c.fill();
            c.restore();

            // holes
            c.save();
            c.globalCompositeOperation = "destination-out";
            c.fillStyle = "black";
            const hole = (x, y, r) => {
                c.beginPath();
                for (let i = 0; i < 6; i++) {
                    const a = Math.PI / 6 + i * Math.PI / 3;
                    if (i) c.lineTo(x + r * Math.cos(a), y + r * Math.sin(a));
                    else c.moveTo(x + r * Math.cos(a), y + r * Math.sin(a));
                }
                c.closePath();
                c.fill();
            };
            for (let row = 0; row < 14; row++) {
                const y = 136 + row * 14.6;
                // how far from the middle holes may reach at this height
                const reach = y < 186 ? 58 : y < 262 ? 60 : y < 300 ? 62 : 62 - (y - 300) * 1.15;
                for (let i = -5; i <= 5; i++) {
                    const x = 100 + (i + (row % 2) / 2) * 16.8;
                    if (Math.abs(x - 100) > reach) continue;
                    if (y < 196 && Math.abs(x - 100) < 12) continue; // the ridge between the buttons
                    if (Math.hypot(x - 100, y - 262) < 25) continue; // room for the badge
                    hole(x, y, 6.6);
                }
            }
            c.restore();

            // badge
            c.fillStyle = "rgba(24,22,14,0.9)";
            c.beginPath(); c.arc(100, 262, 15, 0, 2 * Math.PI); c.fill();
            c.strokeStyle = "rgba(226,204,130,0.75)"; c.lineWidth = 1.6;
            c.beginPath(); c.arc(100, 262, 11, 0, 2 * Math.PI); c.stroke();
            c.beginPath(); c.moveTo(95, 267); c.quadraticCurveTo(96, 256, 105, 256); c.quadraticCurveTo(99, 260, 104, 265); c.stroke();

            // gap between the buttons, the wheel and the DPI button
            c.strokeStyle = "rgba(10,9,5,0.9)"; c.lineWidth = 2.4;
            c.beginPath(); c.moveTo(100, 3); c.lineTo(100, 200); c.stroke();
            c.fillStyle = "#0d0d0d";
            pill(c, 86, 34, 28, 76, 14); c.fill();
            g = c.createLinearGradient(0, 42, 0, 102);
            g.addColorStop(0, "#161616"); g.addColorStop(0.45, "#5c5c5e"); g.addColorStop(1, "#141414");
            c.fillStyle = g;
            pill(c, 92, 42, 16, 60, 7); c.fill();
            c.strokeStyle = "rgba(0,0,0,0.55)"; c.lineWidth = 1.6;
            for (let y = 48; y < 100; y += 6) { c.beginPath(); c.moveTo(93, y); c.lineTo(107, y); c.stroke(); }
            c.fillStyle = "#121210";
            pill(c, 91, 118, 18, 30, 8); c.fill();
            c.fillStyle = "#6b5f36";
            pill(c, 94, 121, 12, 24, 6); c.fill();

            // rim light
            shell(c);
            c.strokeStyle = "rgba(255,240,190,0.22)"; c.lineWidth = 1.4; c.stroke();
        }
    }
}
