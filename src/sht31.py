"""Read an SHT31-D on Raspberry Pi I2C bus 1 without external packages."""

import argparse
from pathlib import Path
import subprocess
import time


BUS = Path("/dev/i2c-1")
I2C_SLAVE = 0x0703


def crc8(data: bytes) -> int:
    crc = 0xFF
    for byte in data:
        crc ^= byte
        for _ in range(8):
            crc = ((crc << 1) ^ (0x31 if crc & 0x80 else 0)) & 0xFF
    return crc


def decode(frame: bytes) -> tuple[float, float]:
    if len(frame) != 6:
        raise ValueError(f"Expected 6 bytes, got {len(frame)}")
    for offset, name in ((0, "temperature"), (3, "humidity")):
        if crc8(frame[offset:offset + 2]) != frame[offset + 2]:
            raise ValueError(f"Invalid {name} checksum")
    temperature = -45 + 175 * int.from_bytes(frame[:2], "big") / 65535
    humidity = 100 * int.from_bytes(frame[3:5], "big") / 65535
    return temperature, humidity


def measure(device) -> tuple[float, float]:
    # SHT3x-DIS single shot: high repeatability, no clock stretching.
    if device.write(b"\x24\x00") != 2:
        raise OSError("Incomplete measurement command")
    time.sleep(0.020)
    return decode(device.read(6))


def read_sensor(address: int = 0x44) -> tuple[float, float]:
    import fcntl

    with BUS.open("r+b", buffering=0) as device:
        fcntl.ioctl(device.fileno(), I2C_SLAVE, address)
        return measure(device)


def enable_i2c() -> None:
    if BUS.exists():
        return
    if not Path("/proc/device-tree/model").read_bytes().startswith(b"Raspberry Pi"):
        raise SystemExit("Setup requires a Raspberry Pi.")
    if subprocess.run(["sudo", "-n", "raspi-config", "nonint", "do_i2c", "0"]).returncode:
        raise SystemExit("On the Pi run sudo raspi-config nonint do_i2c 0, then retry.")
    for _ in range(20):
        if BUS.exists():
            return
        time.sleep(0.1)
    raise SystemExit("I2C enabled. Reboot the Pi when convenient, then retry.")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--setup", action="store_true", help="Enable I2C if bus 1 is absent")
    parser.add_argument("--address", type=lambda s: int(s, 0), choices=(0x44, 0x45), default=0x44)
    parser.add_argument("--watch", action="store_true", help="Repeat every 30 seconds")
    args = parser.parse_args()
    if args.setup:
        enable_i2c()
    while True:
        try:
            temp, rh = read_sensor(args.address)
        except (OSError, ValueError) as error:
            raise SystemExit(f"{BUS} at {args.address:#04x}: {error}") from error
        print(f"{time.strftime('%Y-%m-%d %H:%M:%S')}  {args.address:#04x}  "
              f"{temp:.2f} C  {rh:.2f} %RH  CRC OK", flush=True)
        if not args.watch:
            return
        time.sleep(30)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
