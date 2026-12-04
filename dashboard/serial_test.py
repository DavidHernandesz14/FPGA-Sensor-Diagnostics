import serial

PORT = "COM4"
BAUD_RATE = 115200

try:
    with serial.Serial(PORT, BAUD_RATE, timeout=1) as ser:

        print("Connected to FPGA")
        print("Receiving sensor data...")
        print("-" * 40)

        ser.reset_input_buffer()

        while True:
            data = ser.read(20)

            if data:
                print(data.hex(" ").upper())

except serial.SerialException as e:
    print("Serial communication error:", e)

except KeyboardInterrupt:
    print("\nCommunication stopped.")
