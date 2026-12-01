# Wireless Gear Battery Monitor (Ubuntu / GNOME)

Hiển thị phần trăm pin của chuột và bàn phím kết nối qua đầu thu **USB 2.4GHz** ngay trên thanh **Top Bar** của Ubuntu (GNOME), kèm cảnh báo tự động khi pin xuống thấp.

![Pin chuột và bàn phím trên GNOME Top Bar](image/Pasted%20image.png)

*Minh họa: % pin ATK S1 và AULA F75 hiện trên thanh Top Bar (góc trái).*

---

## 1. Kiến trúc & nguyên lý hoạt động

Khác với Bluetooth (hệ điều hành tự nhận diện pin), thiết bị dùng đầu thu **USB 2.4GHz** giao tiếp qua giao thức riêng của từng hãng trên cổng **USB HID** (`/dev/hidraw*`).

Hệ thống gồm 3 lớp:

1. **Lớp phần cứng (`udev`)**  
   Cấp quyền đọc/ghi `/dev/hidraw*` cho user thường để truy xuất thiết bị mà không cần `sudo`.

2. **Lớp thu thập dữ liệu (CLI)**  
   Truy vấn % pin theo chu kỳ (mặc định `300s` — không gây hao pin hay nặng máy):
   - **Chuột ATK S1 (`373b:1216`):** `atkctl` (`atk-control`)
   - **Bàn phím AULA F75 (`3554:fa09`):** `aula` (`aula-f75-hub`)

3. **Lớp hiển thị & cảnh báo (Executor + Bash)**  
   Script `~/.local/bin/gear-battery.sh` tổng hợp dữ liệu, in ra Top Bar và gửi thông báo khẩn cấp (`notify-send`) khi pin `<= 15%`.

---

## 2. Yêu cầu hệ thống

- **Hệ điều hành:** Ubuntu (GNOME Shell)
- **Phần cứng đã kiểm thử:**
  - Mouse: **ATK S1** (2.4GHz Nano Dongle — VID `373b`, PID `1216`)
  - Keyboard: **AULA F75** (Compx 2.4GHz Receiver — VID `3554`, PID `fa09`)
- **Gói phụ thuộc:** `python3`, `python3-pip`, `python3-hid`, `libnotify-bin`, `git`, `gnome-shell-extension-manager`

---

## 3. Cài đặt từ đầu trên Ubuntu

### Bước 1: Kiểm tra mã thiết bị USB (`VID:PID`)

Cắm 2 đầu thu 2.4GHz vào máy và chạy:

```bash
lsusb
```

Ghi chú cặp mã `xxxx:yyyy` của chuột và bàn phím (ví dụ: `373b:1216` và `3554:fa09`).

### Bước 2: Cấp quyền truy cập USB HID (udev)

Tạo rule để user thường đọc được `/dev/hidraw*`:

```bash
sudo tee /etc/udev/rules.d/99-wireless-gear.rules << 'EOF'
# ATK S1 / MADLIONS 2.4GHz Receiver
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="373b", ATTRS{idProduct}=="1216", MODE="0666", TAG+="uaccess"

# AULA F75 Compx 2.4GHz Receiver
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3554", ATTRS{idProduct}=="fa09", MODE="0666", TAG+="uaccess"
EOF

sudo udevadm control --reload-rules && sudo udevadm trigger
```

Sau khi chạy lệnh trên, **rút cả 2 đầu thu USB 2.4GHz rồi cắm lại** để hệ thống áp dụng quyền mới.

### Bước 3: Cài thư viện & công cụ CLI

```bash
sudo apt update && sudo apt install -y python3-pip python3-hid libnotify-bin git gnome-shell-extension-manager
```

Cài 2 công cụ đọc HID (đóng gói theo `pyproject.toml`):

```bash
# 1. atk-control (chuột ATK S1)
git clone https://github.com/NasirA1991/atk-control.git ~/.local/share/atk-control
pip install ~/.local/share/atk-control --break-system-packages

# 2. aula-f75-hub (bàn phím AULA F75)
git clone https://github.com/bakiakyol/aula-f75-hub.git ~/self_study/battery_hub
pip install ~/self_study/battery_hub --break-system-packages
```

### Bước 4: Tạo script tổng hợp (`~/.local/bin/gear-battery.sh`)

Script đọc pin chuột và phím → gán `Sleep` nếu thiết bị đang ngủ sâu → cảnh báo nếu pin `<= 15%` → in chuỗi ra Top Bar.

```bash
mkdir -p ~/.local/bin
cat << 'EOF' > ~/.local/bin/gear-battery.sh
#!/bin/bash

# 1. Query ATK S1 battery percentage
MOUSE_RAW=$(atkctl battery 2>/dev/null || atkctl --battery 2>/dev/null || atkctl info 2>/dev/null)
MOUSE_BAT=$(echo "$MOUSE_RAW" | grep -oiE 'battery[^0-9]*[0-9]+|[0-9]+%' | grep -oE '[0-9]+' | head -n1)

# 2. Query AULA F75 battery percentage
KB_RAW=$(cd "$HOME/self_study/battery_hub" && python3 -m aula info 2>/dev/null)
KB_BAT=$(echo "$KB_RAW" | grep -oiE 'Battery[^0-9]*[0-9]+' | grep -oE '[0-9]+' | head -n1)

# 3. Format output (fallback to "Sleep" when peripheral is in deep sleep)
MOUSE_STR="${MOUSE_BAT:+${MOUSE_BAT}%}"
MOUSE_STR="${MOUSE_STR:-Sleep}"

KB_STR="${KB_BAT:+${KB_BAT}%}"
KB_STR="${KB_STR:-Sleep}"

# 4. Trigger critical desktop notification if battery <= 15%
if [[ -n "$MOUSE_BAT" && "$MOUSE_BAT" -le 15 ]]; then
    notify-send -u critical "Chuột ATK S1 yếu pin!" "Pin còn ${MOUSE_BAT}% - Hãy cắm sạc."
fi

if [[ -n "$KB_BAT" && "$KB_BAT" -le 15 ]]; then
    notify-send -u critical "Bàn phím AULA F75 yếu pin!" "Pin còn ${KB_BAT}% - Hãy cắm sạc."
fi

# 5. Output status string to GNOME Top Bar
echo "🖱️ ${MOUSE_STR} | ⌨️ ${KB_STR}"
EOF

chmod +x ~/.local/bin/gear-battery.sh
```

Chạy thử trong Terminal (gõ nhẹ 1 phím hoặc di chuột trước nếu thiết bị đang nghỉ):

```bash
~/.local/bin/gear-battery.sh
# Output mẫu: 🖱️ 85% | ⌨️ 100%
```

### Bước 5: Ghim lên Top Bar (tự chạy khi khởi động lại)

1. Mở **Extension Manager** → tab **Browse** → tìm **Executor** (tác giả `raujonas`) → **Install**.
2. Tab **Installed** → bật Executor → mở bánh răng (⚙️), hoặc chạy:

   ```bash
   gnome-extensions prefs executor@raujonas.github.io
   ```

3. Trong cửa sổ cấu hình Executor:
   - Tab vị trí: **Right** (góc trên bên phải, cạnh đồng hồ / Wi-Fi)
   - Gạt **Active** sang bật
   - Nhấn **+** và điền:
     - **Command:** `/home/<username>/.local/bin/gear-battery.sh`  
       (thay `<username>` bằng user của bạn, ví dụ `hatthanh`)
     - **Interval in seconds:** `300` s

---

## 4. Cập nhật khi thay gear mới

1. **Tìm VID:PID** của đầu thu mới: cắm dongle rồi chạy `lsusb`.
2. **Cập nhật udev:** mở `/etc/udev/rules.d/99-wireless-gear.rules`, thêm dòng:

   ```
   SUBSYSTEM=="hidraw", ATTRS{idVendor}=="xxxx", ATTRS{idProduct}=="yyyy", MODE="0666", TAG+="uaccess"
   ```

3. Nạp lại quyền:

   ```bash
   sudo udevadm control --reload-rules && sudo udevadm trigger
   ```

   Rồi rút đầu thu và cắm lại.

4. **Cập nhật lệnh đọc pin** trong `~/.local/bin/gear-battery.sh`:
   - Cùng dòng chip / hãng (ATK, VXE, MADLIONS, AULA): giữ lệnh cũ, chỉ thêm đúng VID:PID ở bước udev.
   - Đổi hãng khác: cài CLI tương ứng và thay `MOUSE_RAW` / `KB_RAW`:
     - **Logitech:** `sudo apt install solaar` → `solaar show`
     - **Razer:** cài `openrazer-daemon` → đọc từ `/sys/bus/hid/drivers/razermouse/.../charge_level`
