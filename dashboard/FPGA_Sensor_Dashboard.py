import serial
import time
import csv
import math
import matplotlib.pyplot as plt

from collections import deque
from datetime import datetime
from pathlib import Path
from matplotlib.animation import FuncAnimation
from packet_decoder import PacketDecoder

# ==========================================
# SYSTEM CONFIGURATION
# ==========================================

PORT = "COM4"
BAUD_RATE = 115200
MAX_SAMPLES = 500
UPDATE_INTERVAL = 50

decoder = PacketDecoder()

ser = serial.Serial(PORT, BAUD_RATE, timeout=0)
ser.reset_input_buffer()

start_time = time.monotonic()

# ==========================================
# DATA STORAGE
# ==========================================

timestamps = deque(maxlen=MAX_SAMPLES)

x_raw = deque(maxlen=MAX_SAMPLES)
y_raw = deque(maxlen=MAX_SAMPLES)
z_raw = deque(maxlen=MAX_SAMPLES)

x_filtered = deque(maxlen=MAX_SAMPLES)
y_filtered = deque(maxlen=MAX_SAMPLES)
z_filtered = deque(maxlen=MAX_SAMPLES)

temperature = deque(maxlen=MAX_SAMPLES)

# ==========================================
# CSV DATA LOGGING
# ==========================================

filename = datetime.now().strftime(
    "sensor_log_%Y%m%d_%H%M%S.csv"
)

log_path = Path(__file__).resolve().parent / filename

csv_file = open(log_path, "w", newline="")
writer = csv.writer(csv_file)

writer.writerow([
    "Time_s",
    "Sequence",
    "X_Raw",
    "Y_Raw",
    "Z_Raw",
    "X_Filtered",
    "Y_Filtered",
    "Z_Filtered",
    "Temperature_C",
    "Temperature_F",
    "Stationary",
    "Motion",
    "Vibration",
    "Accelerometer_Valid",
    "Temperature_Valid",
    "I2C_Error",
    "Temperature_Ready",
    "FIFO_Overflow"
])

print("Connected to FPGA")
print("Logging data to:", log_path)

# ==========================================
# DASHBOARD DESIGN
# ==========================================

plt.style.use("dark_background")

fig, axes = plt.subplots(2, 2, figsize=(15, 9))

fig.canvas.manager.set_window_title(
    "FPGA Real-Time Sensor Diagnostics"
)

fig.patch.set_facecolor("#10151F")

fig.suptitle(
    "FPGA REAL-TIME SENSOR DIAGNOSTICS",
    fontsize=20,
    fontweight="bold"
)

fig.subplots_adjust(
    top=0.90,
    bottom=0.08,
    hspace=0.35,
    wspace=0.25
)

ax_raw = axes[0, 0]
ax_filtered = axes[0, 1]
ax_temp = axes[1, 0]
ax_status = axes[1, 1]

for ax in axes.flat:
    ax.set_facecolor("#192231")

# ==========================================
# RAW ACCELERATION GRAPH
# ==========================================

ax_raw.set_title("Raw Acceleration")
ax_raw.set_xlabel("Time (s)")
ax_raw.set_ylabel("Acceleration (g)")
ax_raw.set_ylim(-2.2, 2.2)
ax_raw.grid(alpha=0.2)

raw_x_line, = ax_raw.plot([], [], color="#FF6262", label="X")
raw_y_line, = ax_raw.plot([], [], color="#51E898", label="Y")
raw_z_line, = ax_raw.plot([], [], color="#58A6FF", label="Z")

ax_raw.legend(loc="upper right")

# ==========================================
# FILTERED ACCELERATION GRAPH
# ==========================================

ax_filtered.set_title("Filtered Acceleration")
ax_filtered.set_xlabel("Time (s)")
ax_filtered.set_ylabel("Acceleration (g)")
ax_filtered.set_ylim(-2.2, 2.2)
ax_filtered.grid(alpha=0.2)

filtered_x_line, = ax_filtered.plot(
    [], [], color="#FF6262", label="X"
)

filtered_y_line, = ax_filtered.plot(
    [], [], color="#51E898", label="Y"
)

filtered_z_line, = ax_filtered.plot(
    [], [], color="#58A6FF", label="Z"
)

ax_filtered.legend(loc="upper right")

# ==========================================
# TEMPERATURE GRAPH
# ==========================================

ax_temp.set_title("Temperature Monitoring")
ax_temp.set_xlabel("Time (s)")
ax_temp.set_ylabel("Temperature (C)")
ax_temp.grid(alpha=0.2)

temp_line, = ax_temp.plot(
    [], [],
    color="#FFB347",
    linewidth=2,
    label="Temperature"
)

ax_temp.legend(loc="upper right")

# ==========================================
# SYSTEM STATUS PANEL
# ==========================================

ax_status.set_title("System Diagnostics")
ax_status.axis("off")

status_text = ax_status.text(
    0.03, 0.98,
    "Waiting for FPGA data...",
    transform=ax_status.transAxes,
    fontsize=11,
    fontfamily="monospace",
    verticalalignment="top",
    linespacing=1.45
)

latest = None
sampling_rate = 0.0
last_rate_time = time.monotonic()
last_packet_count = 0
last_received = None

# ==========================================
# REAL-TIME UPDATE FUNCTION
# ==========================================

def update(frame):

    global latest
    global sampling_rate
    global last_rate_time
    global last_packet_count
    global last_received

    now = time.monotonic()

    # Receive serial data without blocking
    if ser.in_waiting:

        data = ser.read(ser.in_waiting)

        measurements = decoder.decode(data)

        for m in measurements:

            latest = m
            last_received = time.monotonic()

            elapsed = last_received - start_time

            timestamps.append(elapsed)

            x_raw.append(m["x"])
            y_raw.append(m["y"])
            z_raw.append(m["z"])

            x_filtered.append(m["xf"])
            y_filtered.append(m["yf"])
            z_filtered.append(m["zf"])

            temperature.append(
                m["temp_c"] if m["temp_ready"] else math.nan
            )

            # Save each valid packet to CSV
            writer.writerow([
                elapsed,
                m["sequence"],
                m["x"],
                m["y"],
                m["z"],
                m["xf"],
                m["yf"],
                m["zf"],
                m["temp_c"] if m["temp_ready"] else "",
                m["temp_f"] if m["temp_ready"] else "",
                m["stationary"],
                m["motion"],
                m["vibration"],
                m["accel_valid"],
                m["temp_valid"],
                m["i2c_error"],
                m["temp_ready"],
                m["fifo_overflow"]
            ])

    # Calculate packet sampling rate
    if now - last_rate_time >= 1:

        sampling_rate = (
            decoder.valid_packets - last_packet_count
        ) / (now - last_rate_time)

        last_packet_count = decoder.valid_packets
        last_rate_time = now

        csv_file.flush()

    if not timestamps:
        return

    # Update raw acceleration
    raw_x_line.set_data(timestamps, x_raw)
    raw_y_line.set_data(timestamps, y_raw)
    raw_z_line.set_data(timestamps, z_raw)

    # Update filtered acceleration
    filtered_x_line.set_data(timestamps, x_filtered)
    filtered_y_line.set_data(timestamps, y_filtered)
    filtered_z_line.set_data(timestamps, z_filtered)

    # Update temperature
    temp_line.set_data(timestamps, temperature)

    # Maintain scrolling time window
    right = max(10, timestamps[-1])
    left = max(0, right - 10)

    ax_raw.set_xlim(left, right)
    ax_filtered.set_xlim(left, right)
    ax_temp.set_xlim(left, right)

    # Automatically adjust temperature range
    valid_temps = [
        t for t in temperature if math.isfinite(t)
    ]

    if valid_temps:

        ax_temp.set_ylim(
            min(valid_temps) - 1,
            max(valid_temps) + 1
        )

    # ======================================
    # DIAGNOSTIC STATUS
    # ======================================

    if latest is not None:

        if latest["vibration"]:
            motion_status = "HIGH ACTIVITY"
            status_color = "#FF6262"

        elif latest["motion"]:
            motion_status = "MOTION DETECTED"
            status_color = "#FFB347"

        elif latest["stationary"]:
            motion_status = "STATIONARY"
            status_color = "#51E898"

        else:
            motion_status = "UNKNOWN"
            status_color = "white"

        if time.monotonic() - last_received > 2:
            motion_status = "STALE DATA"
            status_color = "#FF6262"

        accel_status = (
            "VERIFIED" if latest["accel_valid"]
            else "ERROR"
        )

        temp_status = (
            "VERIFIED" if latest["temp_valid"]
            else "ERROR"
        )

        i2c_status = (
            "ERROR" if latest["i2c_error"]
            else "NORMAL"
        )

        fifo_status = (
            "OVERFLOW" if latest["fifo_overflow"]
            else "NORMAL"
        )

        if latest["temp_ready"]:

            temp_display = (
                f"{latest['temp_c']:.2f} C / "
                f"{latest['temp_f']:.2f} F"
            )

        else:
            temp_display = "Waiting..."

        status_text.set_text(
            f"SYSTEM: {motion_status}\n\n"

            f"RAW ACCELERATION\n"
            f"X: {latest['x']:+.3f} g\n"
            f"Y: {latest['y']:+.3f} g\n"
            f"Z: {latest['z']:+.3f} g\n\n"

            f"Temperature: {temp_display}\n\n"

            f"Accelerometer: {accel_status}\n"
            f"Temperature sensor: {temp_status}\n"
            f"I2C bus: {i2c_status}\n"
            f"FIFO buffer: {fifo_status}\n\n"

            f"Valid packets:   {decoder.valid_packets}\n"
            f"Invalid packets: {decoder.invalid_packets}\n"
            f"Est. lost:       {decoder.lost_packets}\n"
            f"Sampling rate:   {sampling_rate:.1f} Hz"
        )

        status_text.set_color(status_color)


# ==========================================
# START DASHBOARD
# ==========================================

try:

    animation = FuncAnimation(
        fig,
        update,
        interval=UPDATE_INTERVAL,
        cache_frame_data=False
    )

    plt.show()

finally:

    ser.close()
    csv_file.close()

    print("Serial connection closed.")
    print("Sensor data saved to:", log_path)
