import serial
import struct
import binascii
import time

PORT = "COM4"
BAUD_RATE = 115200

HEADER = b"\xAA\x55"
PACKET_SIZE = 20


class PacketDecoder:

    def __init__(self):
        self.buffer = bytearray()
        self.valid_packets = 0
        self.invalid_packets = 0
        self.lost_packets = 0
        self.previous_sequence = None

    def decode(self, data):

        self.buffer.extend(data)
        measurements = []

        while len(self.buffer) >= PACKET_SIZE:

            # Synchronize packet header
            if self.buffer[:2] != HEADER:
                del self.buffer[0]
                continue

            packet = bytes(self.buffer[:PACKET_SIZE])
            payload = packet[2:18]

            # CRC validation
            received_crc = int.from_bytes(packet[18:20], "big")
            calculated_crc = binascii.crc_hqx(payload, 0xFFFF)

            if received_crc != calculated_crc:
                self.invalid_packets += 1
                del self.buffer[0]
                continue

            del self.buffer[:PACKET_SIZE]

            self.valid_packets += 1

            (
                x_raw,
                y_raw,
                z_raw,
                x_filtered,
                y_filtered,
                z_filtered,
                temperature_raw,
                flags,
                sequence
            ) = struct.unpack(">7h2B", payload)

            # Estimate missing packets
            if self.previous_sequence is not None:
                difference = (sequence - self.previous_sequence) % 256

                if difference > 1:
                    self.lost_packets += difference - 1

            self.previous_sequence = sequence

            temp_c = temperature_raw / 128

            measurement = {
                "sequence": sequence,

                "x": x_raw / 1000,
                "y": y_raw / 1000,
                "z": z_raw / 1000,

                "xf": x_filtered / 1000,
                "yf": y_filtered / 1000,
                "zf": z_filtered / 1000,

                "temp_c": temp_c,
                "temp_f": temp_c * 9 / 5 + 32,

                "stationary": bool(flags & 0x01),
                "motion": bool(flags & 0x02),
                "vibration": bool(flags & 0x04),

                "accel_valid": bool(flags & 0x08),
                "temp_valid": bool(flags & 0x10),
                "i2c_error": bool(flags & 0x20),
                "temp_ready": bool(flags & 0x40),
                "fifo_overflow": bool(flags & 0x80)
            }

            measurements.append(measurement)

        return measurements


# Standalone decoder test
if __name__ == "__main__":

    decoder = PacketDecoder()
    last_display = 0

    try:
        with serial.Serial(PORT, BAUD_RATE, timeout=1) as ser:

            print("Connected to FPGA")
            ser.reset_input_buffer()

            while True:

                data = ser.read(ser.in_waiting or 1)

                for m in decoder.decode(data):

                    if time.monotonic() - last_display < 1:
                        continue

                    last_display = time.monotonic()

                    print(f"Packet: {m['sequence']}")

                    print(
                        f"Raw: X={m['x']:+.3f} "
                        f"Y={m['y']:+.3f} Z={m['z']:+.3f} g"
                    )

                    print(
                        f"Filtered: X={m['xf']:+.3f} "
                        f"Y={m['yf']:+.3f} Z={m['zf']:+.3f} g"
                    )

                    if m["temp_ready"]:
                        print(f"Temperature: {m['temp_c']:.2f} C")
                    else:
                        print("Temperature: Waiting")

                    print("Stationary:", m["stationary"])
                    print("Motion:", m["motion"])
                    print("Vibration alert:", m["vibration"])

                    print("Accelerometer verified:", m["accel_valid"])
                    print("Temperature sensor verified:", m["temp_valid"])
                    print("I2C error:", m["i2c_error"])
                    print("FIFO overflow:", m["fifo_overflow"])

                    print("Valid packets:", decoder.valid_packets)
                    print("Invalid packets:", decoder.invalid_packets)
                    print("Estimated lost packets:", decoder.lost_packets)

                    print("-" * 60)

    except KeyboardInterrupt:
        print("\nCommunication stopped.")

    except serial.SerialException as e:
        print("Serial error:", e)
