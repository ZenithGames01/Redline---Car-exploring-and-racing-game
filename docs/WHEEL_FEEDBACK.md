# Experimental Linux wheel feedback

The Test Track can send steering resistance from the two front tires to Linux devices that expose evdev constant force. The adapter handles force output. Steering and pedals still use Godot's joystick mappings, which must be verified for each wheel model. The game must be launched with the wheel flag to send feedback. If the physical device changes, stop the adapter and choose the new device before restarting.

1. With the wheel connected, identify its `/dev/input/eventN` device and verify that your normal user has access to it.
2. From the checkout root, build the small Linux helper with a C compiler.

   ```sh
   mkdir -p build/wheel
   cc -std=c17 -O2 -Wall -Wextra -Werror tools/wheel/evdev_feedback.c \
     -o build/wheel/redline-wheel-feedback
   ```

3. Start `build/wheel/redline-wheel-feedback /dev/input/eventN`, substituting your wheel's event device. The helper checks for constant-force support.
4. From another terminal, run `godot --path game -- --test-track --wheel-feedback`. You can also pass `-- --test-track --wheel-feedback` to the Linux game executable.
5. Start at low driving speed. Verify that the wheel resists a turn and that feedback stops on pause, focus loss and exit. Stop the adapter with **Ctrl+C** if the force direction feels wrong.

The adapter listens on loopback only. It limits the requested force to 15% of the evdev signed range. The watchdog stops output after 120 ms without a command and the kernel effect lasts at most 150 ms per update. Keep the adapter running only during a test session.

Run `python3 tests/wheel_feedback_check.py build/wheel/redline-wheel-feedback` with the adapter stopped to verify packet decoding and stop behavior in monitor mode. Physical direction, strength and device compatibility still need a wheel playtest.
