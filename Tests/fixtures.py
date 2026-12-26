"""Make CI-only stand-ins on a clean runner. Never overwrite the real resources."""
import base64
import pathlib
import wave

folder = pathlib.Path("Resources")
folder.mkdir(exist_ok=False)
tiny = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
)
for name in ("Mark.png", "AppIcon60x60@2x.png", "AppIcon60x60@3x.png"):
    (folder / name).write_bytes(tiny)

# AVAudioPlayer recognizes the stream format. CI uses silence, never the private recording.
with wave.open(str(folder / "laugh.mp3"), "wb") as audio:
    audio.setnchannels(1)
    audio.setsampwidth(2)
    audio.setframerate(16000)
    audio.writeframes(b"\0\0" * int(6.594 * 16000))
