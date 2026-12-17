# Floating panel

Open Voice Bridge with **Control + Option + Command + V**. By default the panel opens at the bottom right of the display containing the pointer. In the waveform menu, use **Panel Position** to choose a fixed display, change corners, or disable **Keep on Top**. The choices survive a restart. If a fixed display is disconnected, the pointer determines the temporary display. Dragging the panel moves it until the next shortcut or display change.

Check the Voice Bridge title, the speech status and the outlined, empty **Text to speak** field before typing. Check your draft before pressing Return. Avoid selecting the previous answer. If the focus changes, stop and check the field again. A draft stays in the panel until accepted or cleared. The global shortcut does not recover unsent text after quitting.

When another window becomes active, the panel hides its controls and shows a compact preview of the draft or last response. Open it again for a longer view. The red close button hides the panel without unloading the voice. Quit ends the process.

## Local verification

With all copies of Voice Bridge quit, run from the app source folder after building and setting up Qwen.

```sh
bash test-engines.sh
".build/Voice Bridge.app/Contents/MacOS/VoiceBridge" --silent-test --hotkey-test
".build/Voice Bridge.app/Contents/MacOS/VoiceBridge" --silent-test --clipboard-test
```

The layout test checks each corner of every connected display. The shortcut test exercises the registered handler with an in-process event and checks the input outline, draft, focus return and collapsed preview. Check real keyboard delivery separately from another application. The clipboard test uses a private pasteboard. The experimental Control + Option + Command + S shortcut needs a copied message starting with VOICE: and cannot supply a new reply on its own.
