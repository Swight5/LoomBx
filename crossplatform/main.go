package main

import (
	"crypto/rand"
	"crypto/sha256"
	_ "embed"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

//go:embed ui_template.html
var uiTemplate string

//go:embed icon_128.png
var iconPNG []byte

type Capabilities struct {
	FFmpeg      bool `json:"ffmpeg"`
	Magick      bool `json:"magick"`
	Playerctl   bool `json:"playerctl"`
	Wpctl       bool `json:"wpctl"`
	Pactl       bool `json:"pactl"`
	WlClipboard bool `json:"wlClipboard"`
	Xclip       bool `json:"xclip"`
	Wmctrl      bool `json:"wmctrl"`
	Hyprctl     bool `json:"hyprctl"`
	PowerShell  bool `json:"powershell"`
}

type PlatformInfo struct {
	OS           string       `json:"os"`
	Arch         string       `json:"arch"`
	OSRelease    string       `json:"osRelease"`
	Hostname     string       `json:"hostname"`
	CPUCount     int          `json:"cpuCount"`
	DesktopEnv   string       `json:"desktopEnv"`
	HomeDir      string       `json:"homeDir"`
	Capabilities Capabilities `json:"capabilities"`
}

type TelemetrySnapshot struct {
	CPUPercent      float64  `json:"cpuPercent"`
	MemoryUsedGB    float64  `json:"memoryUsedGB"`
	MemoryTotalGB   float64  `json:"memoryTotalGB"`
	MemoryPercent   float64  `json:"memoryPercent"`
	DiskFreeGB      float64  `json:"diskFreeGB"`
	DiskTotalGB     float64  `json:"diskTotalGB"`
	NetworkDownKBps float64  `json:"networkDownKBps"`
	NetworkUpKBps   float64  `json:"networkUpKBps"`
	BatteryPercent  *int     `json:"batteryPercent"`
	IsCharging      bool     `json:"isCharging"`
	TemperatureC    *float64 `json:"temperatureC"`
	ThermalLabel    string   `json:"thermalLabel"`
	UptimeFormatted string   `json:"uptimeFormatted"`
	OSLabel         string   `json:"osLabel"`
}

type TidyMoveItem struct {
	Source      string `json:"source"`
	Destination string `json:"destination"`
	Bucket      string `json:"bucket"`
	Name        string `json:"name"`
}

var (
	platformInfo PlatformInfo
	sessionToken string
	awakeMu      sync.Mutex
	awakeCmd     *exec.Cmd
	awakeActive  bool

	telMu        sync.Mutex
	prevCPUTotal uint64
	prevCPUIdle  uint64
	prevNetRx    uint64
	prevNetTx    uint64
	prevNetTime  time.Time
	bootTime     = time.Now()
)

func hasCmd(name string) bool {
	_, err := exec.LookPath(name)
	return err == nil
}

func detectPlatform() PlatformInfo {
	home, _ := os.UserHomeDir()
	host, _ := os.Hostname()
	desktop := "Desktop"
	if runtime.GOOS == "windows" {
		desktop = "Windows Desktop (Win32/DWM)"
	} else if runtime.GOOS == "linux" {
		xdg := os.Getenv("XDG_CURRENT_DESKTOP")
		if xdg == "" {
			xdg = "Linux Desktop"
		}
		sess := os.Getenv("XDG_SESSION_TYPE")
		if sess == "" {
			if os.Getenv("WAYLAND_DISPLAY") != "" {
				sess = "wayland"
			} else {
				sess = "x11"
			}
		}
		desktop = fmt.Sprintf("%s (%s)", xdg, sess)
	}
	return PlatformInfo{
		OS:         runtime.GOOS,
		Arch:       runtime.GOARCH,
		OSRelease:  runtime.GOOS + "/" + runtime.GOARCH,
		Hostname:   host,
		CPUCount:   runtime.NumCPU(),
		DesktopEnv: desktop,
		HomeDir:    home,
		Capabilities: Capabilities{
			FFmpeg:      hasCmd("ffmpeg"),
			Magick:      hasCmd("magick"),
			Playerctl:   runtime.GOOS == "linux" && hasCmd("playerctl"),
			Wpctl:       runtime.GOOS == "linux" && hasCmd("wpctl"),
			Pactl:       runtime.GOOS == "linux" && hasCmd("pactl"),
			WlClipboard: runtime.GOOS == "linux" && hasCmd("wl-paste"),
			Xclip:       runtime.GOOS == "linux" && hasCmd("xclip"),
			Wmctrl:      runtime.GOOS == "linux" && hasCmd("wmctrl"),
			Hyprctl:     runtime.GOOS == "linux" && hasCmd("hyprctl"),
			PowerShell:  runtime.GOOS == "windows" && hasCmd("powershell"),
		},
	}
}

func formatUptime(sec float64) string {
	s := int(sec)
	if s < 0 {
		s = 0
	}
	d := s / 86400
	h := (s % 86400) / 3600
	m := (s % 3600) / 60
	if d > 0 {
		return fmt.Sprintf("%dd %dh", d, h)
	}
	return fmt.Sprintf("%dh %dm", h, m)
}

func sampleLinuxTelemetry() TelemetrySnapshot {
	telMu.Lock()
	defer telMu.Unlock()

	var cpuPct float64
	if raw, err := os.ReadFile("/proc/stat"); err == nil {
		lines := strings.Split(string(raw), "\n")
		if len(lines) > 0 {
			fields := strings.Fields(lines[0])
			if len(fields) >= 5 {
				var vals []uint64
				for _, f := range fields[1:] {
					v, _ := strconv.ParseUint(f, 10, 64)
					vals = append(vals, v)
				}
				idle := vals[3]
				if len(vals) > 4 {
					idle += vals[4]
				}
				var total uint64
				for _, v := range vals {
					total += v
				}
				if prevCPUTotal > 0 && total > prevCPUTotal {
					dt := float64(total - prevCPUTotal)
					di := float64(idle - prevCPUIdle)
					cpuPct = ((dt - di) / dt) * 100.0
					if cpuPct < 0 {
						cpuPct = 0
					}
					if cpuPct > 100 {
						cpuPct = 100
					}
				}
				prevCPUTotal = total
				prevCPUIdle = idle
			}
		}
	}

	var memTotalKB, memAvailKB float64
	if raw, err := os.ReadFile("/proc/meminfo"); err == nil {
		for _, line := range strings.Split(string(raw), "\n") {
			f := strings.Fields(line)
			if len(f) < 2 {
				continue
			}
			v, _ := strconv.ParseFloat(f[1], 64)
			if f[0] == "MemTotal:" {
				memTotalKB = v
			} else if f[0] == "MemAvailable:" {
				memAvailKB = v
			}
		}
	}
	memTotalGB := memTotalKB / (1024 * 1024)
	memUsedGB := (memTotalKB - memAvailKB) / (1024 * 1024)
	if memUsedGB < 0 {
		memUsedGB = 0
	}
	var memPct float64
	if memTotalGB > 0 {
		memPct = (memUsedGB / memTotalGB) * 100.0
	}

	var downKB, upKB float64
	if raw, err := os.ReadFile("/proc/net/dev"); err == nil {
		var rx, tx uint64
		for _, line := range strings.Split(string(raw), "\n")[2:] {
			trimmed := strings.TrimSpace(line)
			if trimmed == "" || strings.HasPrefix(trimmed, "lo:") {
				continue
			}
			parts := strings.SplitN(trimmed, ":", 2)
			if len(parts) != 2 {
				continue
			}
			cols := strings.Fields(parts[1])
			if len(cols) >= 9 {
				r, _ := strconv.ParseUint(cols[0], 10, 64)
				t, _ := strconv.ParseUint(cols[8], 10, 64)
				rx += r
				tx += t
			}
		}
		now := time.Now()
		if !prevNetTime.IsZero() {
			dt := now.Sub(prevNetTime).Seconds()
			if dt < 0.2 {
				dt = 0.2
			}
			if rx >= prevNetRx {
				downKB = float64(rx-prevNetRx) / 1024.0 / dt
			}
			if tx >= prevNetTx {
				upKB = float64(tx-prevNetTx) / 1024.0 / dt
			}
		}
		prevNetRx = rx
		prevNetTx = tx
		prevNetTime = now
	}

	var batPct *int
	var charging bool
	if entries, err := os.ReadDir("/sys/class/power_supply"); err == nil {
		for _, e := range entries {
			if strings.HasPrefix(e.Name(), "BAT") {
				if b, err := os.ReadFile(filepath.Join("/sys/class/power_supply", e.Name(), "capacity")); err == nil {
					if v, err := strconv.Atoi(strings.TrimSpace(string(b))); err == nil {
						batPct = &v
					}
				}
				if s, err := os.ReadFile(filepath.Join("/sys/class/power_supply", e.Name(), "status")); err == nil {
					charging = strings.EqualFold(strings.TrimSpace(string(s)), "charging")
				}
				break
			}
		}
	}

	var tempC *float64
	if entries, err := os.ReadDir("/sys/class/thermal"); err == nil {
		for _, e := range entries {
			if strings.HasPrefix(e.Name(), "thermal_zone") {
				if b, err := os.ReadFile(filepath.Join("/sys/class/thermal", e.Name(), "temp")); err == nil {
					if v, err := strconv.ParseFloat(strings.TrimSpace(string(b)), 64); err == nil && v > 1000 && v < 130000 {
						c := float64(int((v/1000.0)*10)) / 10.0
						tempC = &c
						break
					}
				}
			}
		}
	}

	var diskFreeGB, diskTotalGB float64
	if out, err := exec.Command("df", "-B1", "/").Output(); err == nil {
		lines := strings.Split(strings.TrimSpace(string(out)), "\n")
		if len(lines) >= 2 {
			cols := strings.Fields(lines[1])
			if len(cols) >= 4 {
				t, _ := strconv.ParseFloat(cols[1], 64)
				f, _ := strconv.ParseFloat(cols[3], 64)
				diskTotalGB = t / 1e9
				diskFreeGB = f / 1e9
			}
		}
	}

	var upSec float64
	if b, err := os.ReadFile("/proc/uptime"); err == nil {
		if fields := strings.Fields(string(b)); len(fields) > 0 {
			upSec, _ = strconv.ParseFloat(fields[0], 64)
		}
	}

	thermal := "Nominal"
	if tempC != nil {
		if *tempC >= 85 {
			thermal = "Hot"
		} else if *tempC >= 68 {
			thermal = "Warm"
		}
	}

	return TelemetrySnapshot{
		CPUPercent:      float64(int(cpuPct*10)) / 10.0,
		MemoryUsedGB:    float64(int(memUsedGB*100)) / 100.0,
		MemoryTotalGB:   float64(int(memTotalGB*10)) / 10.0,
		MemoryPercent:   float64(int(memPct*10)) / 10.0,
		DiskFreeGB:      float64(int(diskFreeGB*10)) / 10.0,
		DiskTotalGB:     float64(int(diskTotalGB*10)) / 10.0,
		NetworkDownKBps: float64(int(downKB)),
		NetworkUpKBps:   float64(int(upKB)),
		BatteryPercent:  batPct,
		IsCharging:      charging,
		TemperatureC:    tempC,
		ThermalLabel:    thermal,
		UptimeFormatted: formatUptime(upSec),
		OSLabel:         fmt.Sprintf("Linux %s (%d cores)", runtime.GOARCH, runtime.NumCPU()),
	}
}

func sampleWindowsTelemetry() TelemetrySnapshot {
	ps := `
$cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
$os = Get-CimInstance Win32_OperatingSystem
$disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$bat = Get-CimInstance Win32_Battery | Select-Object -First 1
$memTot = if ($os) { [double]$os.TotalVisibleMemorySize / 1048576 } else { 16 }
$memFree = if ($os) { [double]$os.FreePhysicalMemory / 1048576 } else { 8 }
[PSCustomObject]@{
  cpu = [double]($cpu)
  memUsed = [math]::Max(0, $memTot - $memFree)
  memTot = $memTot
  diskFree = if ($disk) { [double]$disk.FreeSpace / 1e9 } else { 0 }
  diskTotal = if ($disk) { [double]$disk.Size / 1e9 } else { 0 }
  bat = if ($bat) { [int]$bat.EstimatedChargeRemaining } else { $null }
  chg = if ($bat) { $bat.BatteryStatus -eq 2 } else { $false }
} | ConvertTo-Json -Compress
`
	var parsed struct {
		CPU       float64 `json:"cpu"`
		MemUsed   float64 `json:"memUsed"`
		MemTot    float64 `json:"memTot"`
		DiskFree  float64 `json:"diskFree"`
		DiskTotal float64 `json:"diskTotal"`
		Bat       *int    `json:"bat"`
		Chg       bool    `json:"chg"`
	}
	if out, err := exec.Command("powershell", "-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command", ps).Output(); err == nil {
		_ = json.Unmarshal(out, &parsed)
	}
	var memPct float64
	if parsed.MemTot > 0 {
		memPct = (parsed.MemUsed / parsed.MemTot) * 100.0
	}
	thermal := "Nominal"
	if parsed.CPU > 85 {
		thermal = "Elevated"
	}
	return TelemetrySnapshot{
		CPUPercent:      float64(int(parsed.CPU*10)) / 10.0,
		MemoryUsedGB:    float64(int(parsed.MemUsed*100)) / 100.0,
		MemoryTotalGB:   float64(int(parsed.MemTot*10)) / 10.0,
		MemoryPercent:   float64(int(memPct*10)) / 10.0,
		DiskFreeGB:      float64(int(parsed.DiskFree*10)) / 10.0,
		DiskTotalGB:     float64(int(parsed.DiskTotal*10)) / 10.0,
		BatteryPercent:  parsed.Bat,
		IsCharging:      parsed.Chg,
		ThermalLabel:    thermal,
		UptimeFormatted: formatUptime(time.Since(bootTime).Seconds()),
		OSLabel:         fmt.Sprintf("Windows %s (%d cores)", runtime.GOARCH, runtime.NumCPU()),
	}
}

func sampleTelemetry() TelemetrySnapshot {
	if runtime.GOOS == "windows" {
		return sampleWindowsTelemetry()
	}
	return sampleLinuxTelemetry()
}

func toggleKeepAwake() (bool, string) {
	awakeMu.Lock()
	defer awakeMu.Unlock()
	if awakeActive {
		if awakeCmd != nil && awakeCmd.Process != nil {
			_ = awakeCmd.Process.Kill()
		}
		awakeCmd = nil
		awakeActive = false
		return false, "Keep Awake disabled — normal OS sleep restored."
	}
	var cmd *exec.Cmd
	if runtime.GOOS == "windows" {
		script := `Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class LoomPower { [DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags); }'; [LoomPower]::SetThreadExecutionState(0x80000003) | Out-Null; while ($true) { Start-Sleep -Seconds 30 }`
		cmd = exec.Command("powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", script)
	} else {
		cmd = exec.Command("systemd-inhibit", "--what=idle:sleep", "--who=LoomBx", "--why=User enabled Keep Awake", "sleep", "86400")
	}
	if err := cmd.Start(); err != nil {
		return false, "Keep Awake unavailable: " + err.Error()
	}
	awakeCmd = cmd
	awakeActive = true
	if runtime.GOOS == "windows" {
		return true, "Keep Awake active via Win32 SetThreadExecutionState."
	}
	return true, "Keep Awake active via systemd-inhibit."
}

func bucketForFile(name string) string {
	if strings.HasPrefix(name, ".") {
		return ""
	}
	ext := strings.ToLower(strings.TrimPrefix(filepath.Ext(name), "."))
	switch ext {
	case "png", "jpg", "jpeg", "webp", "gif", "heic", "bmp", "svg", "tiff":
		return "Images"
	case "pdf", "doc", "docx", "txt", "md", "rtf", "xls", "xlsx", "csv", "ppt", "pptx":
		return "Documents"
	case "mp4", "mov", "mkv", "webm", "avi":
		return "Videos"
	case "mp3", "m4a", "wav", "flac", "ogg", "aac":
		return "Audio"
	case "zip", "tar", "gz", "tgz", "7z", "rar", "xz":
		return "Archives"
	case "exe", "msi", "deb", "rpm", "appimage", "dmg", "pkg", "iso":
		return "Installers"
	case "ts", "js", "py", "rs", "go", "swift", "c", "cpp", "json", "yaml", "yml", "sh", "ps1", "html", "css":
		return "Code"
	default:
		return "Other"
	}
}

func previewTidy(folder string) ([]TidyMoveItem, error) {
	entries, err := os.ReadDir(folder)
	if err != nil {
		return nil, err
	}
	var moves []TidyMoveItem
	for _, e := range entries {
		if e.IsDir() {
			continue
		}
		bucket := bucketForFile(e.Name())
		if bucket == "" {
			continue
		}
		moves = append(moves, TidyMoveItem{
			Source:      filepath.Join(folder, e.Name()),
			Destination: filepath.Join(folder, bucket, e.Name()),
			Bucket:      bucket,
			Name:        e.Name(),
		})
	}
	sort.Slice(moves, func(i, j int) bool { return moves[i].Bucket < moves[j].Bucket })
	return moves, nil
}

func applyTidy(folder string) (int, string, error) {
	plan, err := previewTidy(folder)
	if err != nil {
		return 0, "", err
	}
	var done []TidyMoveItem
	for _, m := range plan {
		dir := filepath.Dir(m.Destination)
		if err := os.MkdirAll(dir, 0o755); err != nil {
			continue
		}
		dest := m.Destination
		if _, err := os.Stat(dest); err == nil {
			ext := filepath.Ext(m.Name)
			stem := strings.TrimSuffix(m.Name, ext)
			dest = filepath.Join(dir, fmt.Sprintf("%s_%d%s", stem, time.Now().UnixNano()%10000, ext))
		}
		if err := os.Rename(m.Source, dest); err == nil {
			m.Destination = dest
			done = append(done, m)
		}
	}
	if len(done) > 0 {
		if data, err := json.MarshalIndent(done, "", "  "); err == nil {
			_ = os.WriteFile(filepath.Join(folder, ".loombx-tidy-undo.json"), data, 0o600)
		}
		return len(done), fmt.Sprintf("Organized %d files cleanly (Undo saved locally).", len(done)), nil
	}
	return 0, "Folder is already clean!", nil
}

func undoTidy(folder string) (int, string) {
	manifest := filepath.Join(folder, ".loombx-tidy-undo.json")
	data, err := os.ReadFile(manifest)
	if err != nil {
		return 0, "No undo manifest found in this folder."
	}
	var items []TidyMoveItem
	if err := json.Unmarshal(data, &items); err != nil {
		return 0, "Invalid undo manifest."
	}
	restored := 0
	for i := len(items) - 1; i >= 0; i-- {
		if err := os.Rename(items[i].Destination, items[i].Source); err == nil {
			restored++
		}
	}
	_ = os.Remove(manifest)
	return restored, fmt.Sprintf("Restored %d files back to original paths.", restored)
}

func launchDesktopWindow(url string) {
	appFlag := "--app=" + url
	sizeFlag := "--window-size=1180,760"
	if runtime.GOOS == "windows" {
		candidates := []string{
			`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`,
			`C:\Program Files\Microsoft\Edge\Application\msedge.exe`,
			`C:\Program Files\Google\Chrome\Application\chrome.exe`,
			`C:\Program Files (x86)\Google\Chrome\Application\chrome.exe`,
		}
		for _, exe := range candidates {
			if _, err := os.Stat(exe); err == nil {
				_ = exec.Command(exe, appFlag, sizeFlag).Start()
				return
			}
		}
		_ = exec.Command("cmd", "/c", "start", "", url).Start()
	} else if runtime.GOOS == "linux" {
		for _, b := range []string{"google-chrome", "chromium", "chromium-browser", "brave-browser", "microsoft-edge"} {
			if path, err := exec.LookPath(b); err == nil {
				_ = exec.Command(path, appFlag, sizeFlag).Start()
				return
			}
		}
		_ = exec.Command("xdg-open", url).Start()
	} else {
		_ = exec.Command("open", url).Start()
	}
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func main() {
	headless := false
	for _, arg := range os.Args[1:] {
		if arg == "--version" || arg == "-v" {
			fmt.Printf("LoomBx 1.0.0 (%s/%s) — 100%% Local Desktop Utility\n", runtime.GOOS, runtime.GOARCH)
			return
		}
		if arg == "--headless" || arg == "--no-open" {
			headless = true
		}
	}

	tokBytes := make([]byte, 24)
	_, _ = rand.Read(tokBytes)
	sessionToken = hex.EncodeToString(tokBytes)
	platformInfo = detectPlatform()

	iconDataURI := "data:image/png;base64," + base64.StdEncoding.EncodeToString(iconPNG)
	renderedHTML := strings.ReplaceAll(uiTemplate, "__LOOMBX_TOKEN__", sessionToken)
	renderedHTML = strings.ReplaceAll(renderedHTML, "__LOOMBX_ICON__", iconDataURI)

	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		_, _ = io.WriteString(w, renderedHTML)
	})

	authed := func(next http.HandlerFunc) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			if r.Header.Get("X-LoomBx-Token") != sessionToken {
				writeJSON(w, http.StatusForbidden, map[string]string{"error": "Unauthorized local session token"})
				return
			}
			next(w, r)
		}
	}

	mux.HandleFunc("/api/platform", authed(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, 200, platformInfo)
	}))
	mux.HandleFunc("/api/telemetry", authed(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, 200, sampleTelemetry())
	}))
	mux.HandleFunc("/api/keep-awake", authed(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet {
			awakeMu.Lock()
			act := awakeActive
			awakeMu.Unlock()
			writeJSON(w, 200, map[string]any{"active": act})
			return
		}
		active, msg := toggleKeepAwake()
		writeJSON(w, 200, map[string]any{"active": active, "message": msg})
	}))
	mux.HandleFunc("/api/dark-mode", authed(func(w http.ResponseWriter, r *http.Request) {
		msg := "OS appearance toggle requested"
		if runtime.GOOS == "windows" {
			ps := `$p='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize';$c=(Get-ItemProperty -Path $p -Name AppsUseLightTheme -ErrorAction SilentlyContinue).AppsUseLightTheme;$n=if($c -eq 0){1}else{0};Set-ItemProperty -Path $p -Name AppsUseLightTheme -Value $n;Set-ItemProperty -Path $p -Name SystemUsesLightTheme -Value $n;if($n -eq 0){"Dark"}else{"Light"}`
			if out, err := exec.Command("powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", ps).Output(); err == nil {
				msg = "Windows switched to " + strings.TrimSpace(string(out)) + " mode"
			}
		} else if runtime.GOOS == "linux" {
			cur, _ := exec.Command("gsettings", "get", "org.gnome.desktop.interface", "color-scheme").Output()
			next := "prefer-dark"
			if strings.Contains(string(cur), "dark") {
				next = "default"
			}
			if exec.Command("gsettings", "set", "org.gnome.desktop.interface", "color-scheme", next).Run() == nil {
				msg = "Linux color-scheme set to " + next
			}
		}
		writeJSON(w, 200, map[string]string{"message": msg})
	}))
	mux.HandleFunc("/api/media", authed(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet {
			state := map[string]any{
				"isPlaying": false,
				"title":     "Media Deck Ready",
				"artist":    "OS Media Keys",
				"player":    strings.ToUpper(runtime.GOOS),
			}
			if runtime.GOOS == "linux" && platformInfo.Capabilities.Playerctl {
				if out, err := exec.Command("playerctl", "metadata", "--format", "{{status}}|||{{title}}|||{{artist}}|||{{playerName}}").Output(); err == nil {
					p := strings.Split(strings.TrimSpace(string(out)), "|||")
					if len(p) >= 4 {
						state["isPlaying"] = strings.EqualFold(p[0], "playing")
						state["title"] = p[1]
						state["artist"] = p[2]
						state["player"] = p[3]
					}
				}
			}
			writeJSON(w, 200, state)
			return
		}
		var body struct {
			Action string `json:"action"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		msg := "Media command sent"
		if runtime.GOOS == "windows" {
			vk := 0xB3
			if body.Action == "next" {
				vk = 0xB0
			} else if body.Action == "previous" {
				vk = 0xB1
			}
			ps := fmt.Sprintf(`Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class LoomMedia { [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, int dwExtraInfo); }'; [LoomMedia]::keybd_event(%d,0,0,0); [LoomMedia]::keybd_event(%d,0,2,0)`, vk, vk)
			_ = exec.Command("powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", ps).Run()
			msg = "Sent Win32 media " + body.Action
		} else if platformInfo.Capabilities.Playerctl {
			cmd := body.Action
			if cmd == "playpause" {
				cmd = "play-pause"
			}
			_ = exec.Command("playerctl", cmd).Run()
			msg = "MPRIS " + body.Action + " executed"
		}
		writeJSON(w, 200, map[string]string{"message": msg})
	}))
	mux.HandleFunc("/api/volume", authed(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Percent int `json:"percent"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		if body.Percent < 0 {
			body.Percent = 0
		}
		if body.Percent > 100 {
			body.Percent = 100
		}
		if runtime.GOOS == "linux" {
			if platformInfo.Capabilities.Wpctl {
				_ = exec.Command("wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", fmt.Sprintf("%.2f", float64(body.Percent)/100.0)).Run()
			} else if platformInfo.Capabilities.Pactl {
				_ = exec.Command("pactl", "set-sink-volume", "@DEFAULT_SINK@", fmt.Sprintf("%d%%", body.Percent)).Run()
			}
		}
		writeJSON(w, 200, map[string]string{"message": fmt.Sprintf("Volume set to %d%%", body.Percent)})
	}))
	mux.HandleFunc("/api/mic-mute", authed(func(w http.ResponseWriter, r *http.Request) {
		if runtime.GOOS == "linux" {
			if platformInfo.Capabilities.Wpctl {
				_ = exec.Command("wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle").Run()
			} else if platformInfo.Capabilities.Pactl {
				_ = exec.Command("pactl", "set-source-mute", "@DEFAULT_SOURCE@", "toggle").Run()
			}
		}
		writeJSON(w, 200, map[string]string{"message": "Toggled microphone mute"})
	}))
	mux.HandleFunc("/api/snap", authed(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Preset string `json:"preset"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		msg := "Window snap: " + body.Preset
		if runtime.GOOS == "windows" {
			ps := fmt.Sprintf(`Add-Type -AssemblyName System.Windows.Forms; Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public class LoomWin { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int nWidth, int nHeight, bool bRepaint); }'; $wa=[System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea; $h=[LoomWin]::GetForegroundWindow(); $x=$wa.X; $y=$wa.Y; $w=$wa.Width; $ht=$wa.Height; switch("%s"){ "left"{$w=[int]($w/2)} "right"{$x+=[int]($w/2);$w=[int]($w/2)} "top"{$ht=[int]($ht/2)} "bottom"{$y+=[int]($ht/2);$ht=[int]($ht/2)} "center"{$nx=[int]($w*0.72);$ny=[int]($ht*0.78);$x+=[int](($w-$nx)/2);$y+=[int](($ht-$ny)/2);$w=$nx;$ht=$ny} }; [LoomWin]::MoveWindow($h,$x,$y,$w,$ht,$true) | Out-Null`, body.Preset)
			_ = exec.Command("powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", ps).Run()
			msg = "Snapped Windows foreground window → " + body.Preset
		} else if platformInfo.Capabilities.Wmctrl {
			if body.Preset == "maximize" {
				_ = exec.Command("wmctrl", "-r", ":ACTIVE:", "-b", "add,maximized_vert,maximized_horz").Run()
			} else {
				_ = exec.Command("wmctrl", "-r", ":ACTIVE:", "-b", "remove,maximized_vert,maximized_horz").Run()
			}
			msg = "Snapped Linux window → " + body.Preset
		}
		writeJSON(w, 200, map[string]string{"message": msg})
	}))
	mux.HandleFunc("/api/clipboard", authed(func(w http.ResponseWriter, r *http.Request) {
		var txt string
		if runtime.GOOS == "windows" {
			if out, err := exec.Command("powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", "Get-Clipboard -Raw").Output(); err == nil {
				txt = strings.TrimSpace(string(out))
			}
		} else if platformInfo.Capabilities.WlClipboard {
			if out, err := exec.Command("wl-paste", "--no-newline").Output(); err == nil {
				txt = strings.TrimSpace(string(out))
			}
		} else if platformInfo.Capabilities.Xclip {
			if out, err := exec.Command("xclip", "-o", "-selection", "clipboard").Output(); err == nil {
				txt = strings.TrimSpace(string(out))
			}
		}
		writeJSON(w, 200, map[string]string{"text": txt})
	}))
	mux.HandleFunc("/api/clipboard/set", authed(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Text string `json:"text"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		ok := false
		var cmd *exec.Cmd
		if runtime.GOOS == "windows" {
			cmd = exec.Command("powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", "$input | Set-Clipboard")
		} else if platformInfo.Capabilities.WlClipboard {
			cmd = exec.Command("wl-copy")
		} else if platformInfo.Capabilities.Xclip {
			cmd = exec.Command("xclip", "-i", "-selection", "clipboard")
		}
		if cmd != nil {
			cmd.Stdin = strings.NewReader(body.Text)
			ok = cmd.Run() == nil
		}
		writeJSON(w, 200, map[string]bool{"ok": ok})
	}))
	mux.HandleFunc("/api/tidy/preview", authed(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Folder string `json:"folder"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		moves, err := previewTidy(body.Folder)
		if err != nil {
			writeJSON(w, 400, map[string]string{"error": err.Error()})
			return
		}
		writeJSON(w, 200, map[string]any{"moves": moves})
	}))
	mux.HandleFunc("/api/tidy/apply", authed(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Folder string `json:"folder"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		n, msg, err := applyTidy(body.Folder)
		if err != nil {
			writeJSON(w, 400, map[string]string{"error": err.Error()})
			return
		}
		writeJSON(w, 200, map[string]any{"moved": n, "message": msg})
	}))
	mux.HandleFunc("/api/tidy/undo", authed(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Folder string `json:"folder"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		n, msg := undoTidy(body.Folder)
		writeJSON(w, 200, map[string]any{"restored": n, "message": msg})
	}))
	mux.HandleFunc("/api/file/hash", authed(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Path string `json:"path"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		f, err := os.Open(body.Path)
		if err != nil {
			writeJSON(w, 400, map[string]string{"error": err.Error()})
			return
		}
		defer f.Close()
		h := sha256.New()
		_, _ = io.Copy(h, f)
		writeJSON(w, 200, map[string]string{"sha256": hex.EncodeToString(h.Sum(nil))})
	}))

	// Bind strictly to loopback 127.0.0.1 ephemeral port
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		fmt.Fprintln(os.Stderr, "Failed to bind loopback:", err)
		os.Exit(1)
	}
	url := fmt.Sprintf("http://%s/", ln.Addr().String())
	fmt.Printf("LoomBx running locally at %s (%s/%s)\n", url, runtime.GOOS, runtime.GOARCH)
	if !headless {
		go launchDesktopWindow(url)
	}
	_ = http.Serve(ln, mux)
}
