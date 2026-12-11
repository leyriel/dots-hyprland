import qs.modules.common
import QtQuick
import QtQuick.Controls.Material
import QtQuick.Controls

/**
 * Material 3 styled TextArea (filled style)
 * https://m3.material.io/components/text-fields/overview
 * Note: We don't use NativeRendering because it makes the small placeholder text look weird
 */
TextArea {
    id: root
    readonly property bool typingAnimationEnabled: Config.options.appearance.smoothTyping && !readOnly
    Material.theme: Material.System
    Material.accent: Appearance.m3colors.m3primary
    Material.primary: Appearance.m3colors.m3primary
    Material.background: Appearance.m3colors.m3surface
    Material.foreground: Appearance.m3colors.m3onSurface
    Material.containerStyle: Material.Filled
    renderType: Text.QtRendering

    selectedTextColor: Appearance.m3colors.m3onSecondaryContainer
    selectionColor: Appearance.colors.colSecondaryContainer
    placeholderTextColor: Appearance.m3colors.m3outline

    background: Rectangle {
        implicitHeight: 56
        color: Appearance.m3colors.m3surface
        topLeftRadius: 4
        topRightRadius: 4
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            color: root.focus ? Appearance.m3colors.m3primary : 
                root.hovered ? Appearance.m3colors.m3outline : Appearance.m3colors.m3outlineVariant

            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }
    }

    font {
        family: Appearance.font.family.main
        pixelSize: Appearance?.font.pixelSize.small ?? 15
        hintingPreference: Font.PreferFullHinting
        variableAxes: Appearance.font.variableAxes.main
    }
    wrapMode: TextEdit.Wrap

    Keys.enabled: typingAnimationEnabled
    Keys.onPressed: event => {
        const letter = event.text;
        if (inputMethodComposing || selectionStart !== selectionEnd ||
                (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) ||
                letter.length !== 1 || !letter.trim())
            return;

        const position = cursorPosition;
        const previousLength = length;
        // Let TextArea handle the key normally, then reveal only its inserted glyph.
        Qt.callLater(() => {
            if (!typingAnimationEnabled || !activeFocus || inputMethodComposing ||
                    cursorPosition !== position + 1 || length !== previousLength + 1 ||
                    text.charAt(position) !== letter)
                return;

            const start = positionToRectangle(position);
            const end = positionToRectangle(position + 1);
            if (start.y !== end.y || end.x - start.x <= 1)
                return;

            glyphCover.x = start.x;
            glyphCover.y = start.y;
            glyphCover.width = end.x - start.x - 1;
            glyphCover.height = start.height;
            revealGlyph.restart();
        });
    }

    onTextChanged: revealGlyph.stop()
    onActiveFocusChanged: {
        if (!activeFocus)
            revealGlyph.stop();
    }
    onTypingAnimationEnabledChanged: {
        if (!typingAnimationEnabled)
            revealGlyph.stop();
    }

    Rectangle {
        id: glyphCover
        z: 1
        visible: revealGlyph.running
        color: Appearance.m3colors.m3surface
        opacity: 0.65

        // Shrink the cover towards the caret so the glyph is revealed left to right.
        transform: Scale {
            id: coverScale
            origin.x: glyphCover.width
        }

        NumberAnimation {
            id: revealGlyph
            target: coverScale
            property: "xScale"
            from: 1
            to: 0
            duration: Appearance.animationCurves.expressiveEffectsDuration * 0.6
            easing.type: Easing.Linear
        }
    }
}
