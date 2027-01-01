#include "flutter_window.h"

#include <cstdint>
#include <cstring>
#include <optional>
#include <vector>

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr size_t kMaxClipboardImageBytes = 10 * 1024 * 1024;

std::optional<flutter::EncodableMap> ReadClipboardImage(HWND hwnd) {
  if (!OpenClipboard(hwnd)) {
    return std::nullopt;
  }

  // Prefer PNG clipboard format first (preserves transparency).
  const UINT png_format = RegisterClipboardFormatW(L"PNG");
  if (png_format != 0 && IsClipboardFormatAvailable(png_format)) {
    HANDLE handle = GetClipboardData(png_format);
    if (handle != nullptr) {
      const size_t size = GlobalSize(handle);
      if (size > 0 && size <= kMaxClipboardImageBytes) {
        const void* ptr = GlobalLock(handle);
        if (ptr != nullptr) {
          std::vector<uint8_t> bytes(size);
          std::memcpy(bytes.data(), ptr, size);
          GlobalUnlock(handle);
          CloseClipboard();
          flutter::EncodableMap map;
          map[flutter::EncodableValue("bytes")] = flutter::EncodableValue(bytes);
          map[flutter::EncodableValue("mimeType")] =
              flutter::EncodableValue("image/png");
          return map;
        }
      }
    }
  }

  // Fallback to CF_DIB (Snipping Tool, PrtScn, browser Copy Image) -> BMP.
  if (IsClipboardFormatAvailable(CF_DIB)) {
    HANDLE handle = GetClipboardData(CF_DIB);
    if (handle != nullptr) {
      const size_t dib_size = GlobalSize(handle);
      if (dib_size >= sizeof(BITMAPINFOHEADER) &&
          dib_size + 14 <= kMaxClipboardImageBytes) {
        const uint8_t* dib = static_cast<const uint8_t*>(GlobalLock(handle));
        if (dib != nullptr) {
          BITMAPINFOHEADER header;
          std::memcpy(&header, dib, sizeof(header));
          DWORD color_count = 0;
          if (header.biBitCount <= 8) {
            color_count = header.biClrUsed > 0
                              ? header.biClrUsed
                              : (1u << header.biBitCount);
          } else if (header.biCompression == BI_BITFIELDS &&
                     header.biSize == sizeof(BITMAPINFOHEADER)) {
            color_count = 3;
          }
          const size_t header_size = static_cast<size_t>(header.biSize);
          const size_t color_bytes = static_cast<size_t>(color_count) * 4;
          if (header_size <= dib_size &&
              color_bytes <= dib_size - header_size) {
            const size_t offset = 14 + header_size + color_bytes;
            BITMAPFILEHEADER file_header{};
            file_header.bfType = 0x4D42;  // 'BM'
            file_header.bfSize = static_cast<DWORD>(14 + dib_size);
            file_header.bfOffBits = static_cast<DWORD>(offset);

            std::vector<uint8_t> bytes(14 + dib_size);
            std::memcpy(bytes.data(), &file_header, 14);
            std::memcpy(bytes.data() + 14, dib, dib_size);
            GlobalUnlock(handle);
            CloseClipboard();
            flutter::EncodableMap map;
            map[flutter::EncodableValue("bytes")] =
                flutter::EncodableValue(bytes);
            map[flutter::EncodableValue("mimeType")] =
                flutter::EncodableValue("image/bmp");
            return map;
          }
          GlobalUnlock(handle);
        }
      }
    }
  }

  CloseClipboard();
  return std::nullopt;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  clipboard_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "alpha/clipboard",
          &flutter::StandardMethodCodec::GetInstance());
  HWND window_handle = GetHandle();
  clipboard_channel_->SetMethodCallHandler(
      [window_handle](
          const flutter::MethodCall<flutter::EncodableValue>& call,
          std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
              result) {
        if (call.method_name() == "getClipboardImage") {
          auto image = ReadClipboardImage(window_handle);
          if (image.has_value()) {
            result->Success(flutter::EncodableValue(*image));
          } else {
            result->Success();
          }
          return;
        }
        result->NotImplemented();
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (clipboard_channel_) {
    clipboard_channel_->SetMethodCallHandler(nullptr);
    clipboard_channel_ = nullptr;
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
