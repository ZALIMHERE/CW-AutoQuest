$ErrorActionPreference = "Stop"
$base = $PSScriptRoot
$jsPath = "$base\installation and update\autoquest.js"
$logoPng = "$base\logo.png"
$icoPath = "$base\AutoQuest.ico"
$exePath = "$base\AutoQuest_Installer.exe"
$csPath = "$env:TEMP\AutoQuestSetup_rebuild.cs"
$manifestPath = "$env:TEMP\AutoQuestSetup_rebuild.manifest"
$resPath = "$env:TEMP\CWAutoQuestSetup.Resources.resources"

if (-not (Test-Path $jsPath)) { Write-Host "Missing $jsPath!" -ForegroundColor Red; pause; exit }
Stop-Process -Name "AutoQuest_Installer" -Force -ErrorAction SilentlyContinue

# 1. Update Read-Only permanent backup
$permJs = "$base\autoquest.PERMANENT.backup.js"
if (Test-Path $permJs) { Set-ItemProperty -Path $permJs -Name IsReadOnly -Value $false }
Copy-Item $jsPath $permJs -Force
Set-ItemProperty -Path $permJs -Name IsReadOnly -Value $true
Write-Host "[1/4] Updated Read-Only backup: autoquest.PERMANENT.backup.js" -ForegroundColor Green

# 2. Prepare standard WinForms .resources and compile AutoQuest_Installer.exe
Add-Type -AssemblyName System.Drawing
$srcLogo = [System.Drawing.Image]::FromFile($logoPng)
$logoBmp = New-Object System.Drawing.Bitmap(300, 300)
$lgG = [System.Drawing.Graphics]::FromImage($logoBmp)
$lgG.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$lgG.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$lgG.DrawImage($srcLogo, 0, 0, 300, 300)
$lgG.Dispose()
$srcLogo.Dispose()

$scriptContent = [System.IO.File]::ReadAllText($jsPath, [System.Text.Encoding]::UTF8)
$rw = New-Object System.Resources.ResourceWriter($resPath)
try {
    $rw.AddResource("LogoImage", $logoBmp)
    $rw.AddResource("ScriptText", $scriptContent)
    $rw.Generate()
} finally {
    $rw.Close()
    $logoBmp.Dispose()
}

$manifestXml = @'
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
  <assemblyIdentity version="1.0.0.0" name="CWAutoQuest.Setup"/>
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v2">
    <security>
      <requestedPrivileges xmlns="urn:schemas-microsoft-com:asm.v3">
        <requestedExecutionLevel level="asInvoker" uiAccess="false"/>
      </requestedPrivileges>
    </security>
  </trustInfo>
</assembly>
'@
[System.IO.File]::WriteAllText($manifestPath, $manifestXml, [System.Text.UTF8Encoding]::new($false))

$csCode = @'
using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Reflection;
using System.Resources;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: AssemblyTitle("CW AutoQuest Setup")]
[assembly: AssemblyDescription("Installer for CW AutoQuest Vencord utility")]
[assembly: AssemblyProduct("CW AutoQuest")]
[assembly: AssemblyCompany("CrackWorld Team")]
[assembly: AssemblyCopyright("Copyright (c) CrackWorld Team 2026")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

namespace CWAutoQuestSetup
{
    internal static class UiHelpers
    {
        public static GraphicsPath CreateRoundedRect(Rectangle bounds, int radius)
        {
            int diameter = radius * 2;
            var path = new GraphicsPath();
            path.AddArc(bounds.X, bounds.Y, diameter, diameter, 180, 90);
            path.AddArc(bounds.Right - diameter, bounds.Y, diameter, diameter, 270, 90);
            path.AddArc(bounds.Right - diameter, bounds.Bottom - diameter, diameter, diameter, 0, 90);
            path.AddArc(bounds.X, bounds.Bottom - diameter, diameter, diameter, 90, 90);
            path.CloseFigure();
            return path;
        }
    }

    internal class RoundedButton : Control
    {
        public Color FillColor { get; set; }
        public Color HoverColor { get; set; }
        public Color BorderColor { get; set; }
        private bool _hovered;

        public RoundedButton()
        {
            SetStyle(
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint |
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.SupportsTransparentBackColor,
                true
            );
            BackColor = Color.Transparent;
            ForeColor = Color.White;
            Font = new Font("Segoe UI", 9.8f, FontStyle.Bold);
            Cursor = Cursors.Hand;
            FillColor = Color.FromArgb(34, 24, 28);
            HoverColor = Color.FromArgb(52, 34, 40);
            BorderColor = Color.FromArgb(85, 255, 255, 255);
        }

        protected override void OnMouseEnter(EventArgs e)
        {
            _hovered = true;
            Invalidate();
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            _hovered = false;
            Invalidate();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (Width <= 0 || Height <= 0) return;
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            var rect = new Rectangle(0, 0, Width - 1, Height - 1);
            using (var path = UiHelpers.CreateRoundedRect(rect, 8))
            using (var brush = new SolidBrush(!Enabled ? Color.FromArgb(40, 35, 38) : (_hovered ? HoverColor : FillColor)))
            {
                e.Graphics.FillPath(brush, path);
                if (BorderColor.A > 0)
                {
                    using (var pen = new Pen(BorderColor, 1f))
                        e.Graphics.DrawPath(pen, path);
                }
            }
            TextRenderer.DrawText(
                e.Graphics,
                Text,
                Font,
                rect,
                Enabled ? ForeColor : Color.Gray,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter
            );
        }
    }

    internal class GlassCard : Panel
    {
        public GlassCard()
        {
            SetStyle(
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint |
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.SupportsTransparentBackColor,
                true
            );
            BackColor = Color.Transparent;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (Width <= 0 || Height <= 0) return;
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            var rect = new Rectangle(0, 0, Width - 1, Height - 1);
            using (var path = UiHelpers.CreateRoundedRect(rect, 12))
            using (var brush = new SolidBrush(Color.FromArgb(205, 19, 14, 17)))
            using (var pen = new Pen(Color.FromArgb(75, 239, 68, 68), 1f))
            {
                e.Graphics.FillPath(brush, path);
                e.Graphics.DrawPath(pen, path);
            }
        }
    }

    internal class PathInputBox : Panel
    {
        public TextBox Input { get; private set; }

        public PathInputBox(string initialText)
        {
            SetStyle(
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint |
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.SupportsTransparentBackColor,
                true
            );
            BackColor = Color.Transparent;
            Input = new TextBox
            {
                Text = initialText,
                ReadOnly = true,
                BorderStyle = BorderStyle.None,
                BackColor = Color.FromArgb(16, 12, 14),
                ForeColor = Color.FromArgb(215, 215, 225),
                Font = new Font("Segoe UI", 9.8f),
                Location = new Point(12, 9),
                Width = 602,
                Cursor = Cursors.Default
            };
            Controls.Add(Input);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (Width <= 0 || Height <= 0) return;
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            var rect = new Rectangle(0, 0, Width - 1, Height - 1);
            using (var path = UiHelpers.CreateRoundedRect(rect, 8))
            using (var brush = new SolidBrush(Color.FromArgb(16, 12, 14)))
            using (var pen = new Pen(Color.FromArgb(65, 255, 255, 255), 1f))
            {
                e.Graphics.FillPath(brush, path);
                e.Graphics.DrawPath(pen, path);
            }
        }
    }

    internal class SetupForm : Form
    {
        private readonly Image _logoImage;
        private readonly PathInputBox _dirInput;
        private readonly RoundedButton _cancelButton;
        private readonly RoundedButton _installButton;
        private readonly Label _statusLabel;
        private int _progressPercent;
        private bool _progressVisible;
        private bool _dragging;
        private bool _installDone;
        private Point _dragStart;

        public SetupForm()
        {
            _logoImage = LoadEmbeddedLogo();
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.CenterScreen;
            Size = new Size(710, 405);
            BackColor = Color.FromArgb(12, 9, 11);
            DoubleBuffered = true;
            Text = "AutoQuest Setup";
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            using (var windowPath = UiHelpers.CreateRoundedRect(new Rectangle(0, 0, Width, Height), 14))
                Region = new Region(windowPath);

            MouseDown += (s, e) => { if (e.Button == MouseButtons.Left) { _dragging = true; _dragStart = e.Location; } };
            MouseMove += (s, e) => { if (_dragging) Location = new Point(Left + e.X - _dragStart.X, Top + e.Y - _dragStart.Y); };
            MouseUp += (s, e) => { _dragging = false; };

            var minimizeBtn = new Label
            {
                Text = "\u2014",
                ForeColor = Color.FromArgb(190, 190, 200),
                BackColor = Color.Transparent,
                Font = new Font("Segoe UI", 10f, FontStyle.Bold),
                Size = new Size(34, 30),
                Location = new Point(630, 9),
                TextAlign = ContentAlignment.MiddleCenter,
                Cursor = Cursors.Hand
            };
            minimizeBtn.Click += (s, e) => WindowState = FormWindowState.Minimized;

            var closeBtn = new Label
            {
                Text = "\u2715",
                ForeColor = Color.FromArgb(190, 190, 200),
                BackColor = Color.Transparent,
                Font = new Font("Segoe UI", 11f),
                Size = new Size(34, 30),
                Location = new Point(666, 9),
                TextAlign = ContentAlignment.MiddleCenter,
                Cursor = Cursors.Hand
            };
            closeBtn.Click += (s, e) => Close();

            var titleLabel = new Label
            {
                Text = "Welcome to AutoQuest Setup",
                ForeColor = Color.White,
                BackColor = Color.Transparent,
                Font = new Font("Segoe UI", 19f, FontStyle.Bold),
                AutoSize = true,
                Location = new Point(24, 54)
            };

            var subtitleLabel = new Label
            {
                Text = "Fast, sleek, one-click Discord Quest Utility.",
                ForeColor = Color.FromArgb(180, 180, 190),
                BackColor = Color.Transparent,
                Font = new Font("Segoe UI", 10f),
                AutoSize = true,
                Location = new Point(26, 94)
            };

            var card = new GlassCard { Location = new Point(24, 136), Size = new Size(662, 102) };
            var dirLabel = new Label
            {
                Text = "Destination Directory (Locked):",
                ForeColor = Color.White,
                BackColor = Color.Transparent,
                Font = new Font("Segoe UI", 9.5f, FontStyle.Bold),
                AutoSize = true,
                Location = new Point(18, 16)
            };

            string defaultVencordDist = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                "Vencord",
                "dist"
            );
            _dirInput = new PathInputBox(defaultVencordDist) { Location = new Point(18, 44), Size = new Size(626, 36) };
            card.Controls.AddRange(new Control[] { dirLabel, _dirInput });

            _statusLabel = new Label
            {
                Text = "",
                ForeColor = Color.FromArgb(248, 113, 113),
                BackColor = Color.Transparent,
                Font = new Font("Segoe UI", 9.5f, FontStyle.Bold),
                AutoSize = true,
                Location = new Point(26, 260)
            };

            _cancelButton = new RoundedButton
            {
                Text = "Cancel",
                Location = new Point(458, 342),
                Size = new Size(106, 38),
                FillColor = Color.FromArgb(26, 20, 23),
                HoverColor = Color.FromArgb(44, 32, 37),
                BorderColor = Color.FromArgb(80, 255, 255, 255)
            };
            _cancelButton.Click += (s, e) => Close();

            _installButton = new RoundedButton
            {
                Text = "Install",
                Location = new Point(576, 342),
                Size = new Size(110, 38),
                FillColor = Color.FromArgb(220, 38, 38),
                HoverColor = Color.FromArgb(239, 68, 68),
                BorderColor = Color.Transparent
            };
            _installButton.Click += async (s, e) =>
            {
                if (_installDone)
                {
                    string updaterExe = Path.Combine(
                        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                        "Discord",
                        "Update.exe"
                    );
                    if (File.Exists(updaterExe))
                        Process.Start(updaterExe, "--processStart Discord.exe");
                    Close();
                    return;
                }
                await RunInstallAsync();
            };

            Controls.AddRange(new Control[] { minimizeBtn, closeBtn, titleLabel, subtitleLabel, card, _statusLabel, _cancelButton, _installButton });
        }

        private static readonly ResourceManager ResMgr = new ResourceManager("CWAutoQuestSetup.Resources", typeof(SetupForm).Assembly);

        private static Image LoadEmbeddedLogo()
        {
            return ResMgr.GetObject("LogoImage") as Image;
        }

        private static string LoadEmbeddedScript()
        {
            string script = ResMgr.GetString("ScriptText");
            if (string.IsNullOrEmpty(script))
                throw new InvalidOperationException("Installer script resource not found.");
            return script;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (ClientRectangle.Width <= 0 || ClientRectangle.Height <= 0) return;
            base.OnPaint(e);
            var g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;

            using (var bgBrush = new LinearGradientBrush(ClientRectangle, Color.FromArgb(12, 9, 11), Color.FromArgb(32, 11, 16), 35f))
                g.FillRectangle(bgBrush, ClientRectangle);

            var glowRect = new Rectangle((Width - 420) / 2, (Height - 420) / 2 + 10, 420, 420);
            using (var glowPath = new GraphicsPath())
            {
                glowPath.AddEllipse(glowRect);
                using (var glowBrush = new PathGradientBrush(glowPath))
                {
                    glowBrush.CenterColor = Color.FromArgb(65, 220, 38, 38);
                    glowBrush.SurroundColors = new Color[] { Color.Transparent };
                    g.FillEllipse(glowBrush, glowRect);
                }
            }

            if (_logoImage != null)
            {
                int size = 300;
                var matrix = new ColorMatrix { Matrix33 = 0.42f };
                using (var attrs = new ImageAttributes())
                {
                    attrs.SetColorMatrix(matrix, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
                    g.DrawImage(
                        _logoImage,
                        new Rectangle((Width - size) / 2, (Height - size) / 2 + 10, size, size),
                        0, 0, _logoImage.Width, _logoImage.Height,
                        GraphicsUnit.Pixel,
                        attrs
                    );
                }
                using (var clipPath = new GraphicsPath())
                {
                    clipPath.AddEllipse(22, 13, 20, 20);
                    g.SetClip(clipPath);
                    g.DrawImage(_logoImage, 22, 13, 20, 20);
                    g.ResetClip();
                }
            }

            using (var titleFont = new Font("Segoe UI", 9.5f))
            using (var titleBrush = new SolidBrush(Color.FromArgb(225, 225, 230)))
                g.DrawString("AutoQuest Setup", titleFont, titleBrush, 50, 15);

            using (var creditFont = new Font("Consolas", 10.2f, FontStyle.Bold))
            using (var heartFont = new Font("Segoe UI Symbol", 10.5f))
            using (var textBrush = new SolidBrush(Color.FromArgb(225, 205, 210)))
            using (var heartBrush = new SolidBrush(Color.FromArgb(239, 68, 68)))
            using (var brandBrush = new SolidBrush(Color.FromArgb(248, 113, 113)))
            {
                float cx = 24f, cy = 352f;
                g.DrawString("Made with", creditFont, textBrush, cx, cy);
                cx += g.MeasureString("Made with", creditFont).Width + 3f;
                g.DrawString("\u2764", heartFont, heartBrush, cx, cy - 1f);
                cx += g.MeasureString("\u2764", heartFont).Width + 3f;
                g.DrawString("by", creditFont, textBrush, cx, cy);
                cx += g.MeasureString("by", creditFont).Width + 4f;
                g.DrawString("CrackWorld team", creditFont, brandBrush, cx, cy);
            }

            if (_progressVisible)
            {
                var trackRect = new Rectangle(26, 290, 658, 8);
                using (var trackPath = UiHelpers.CreateRoundedRect(trackRect, 4))
                using (var trackBrush = new SolidBrush(Color.FromArgb(35, 24, 28)))
                    g.FillPath(trackBrush, trackPath);

                int fillWidth = (int)(658 * (_progressPercent / 100.0));
                if (fillWidth > 4)
                {
                    var fillRect = new Rectangle(26, 290, fillWidth, 8);
                    using (var fillPath = UiHelpers.CreateRoundedRect(fillRect, 4))
                    using (var fillBrush = new LinearGradientBrush(fillRect, Color.FromArgb(220, 38, 38), Color.FromArgb(248, 113, 113), 0f))
                        g.FillPath(fillBrush, fillPath);
                }
            }

            using (var borderPath = UiHelpers.CreateRoundedRect(new Rectangle(0, 0, Width - 1, Height - 1), 14))
            using (var borderPen = new Pen(Color.FromArgb(95, 239, 68, 68), 1f))
                g.DrawPath(borderPen, borderPath);
        }

        private void SetProgress(int percent, string message, Color? color = null)
        {
            _progressVisible = true;
            _progressPercent = percent;
            _statusLabel.ForeColor = color ?? Color.FromArgb(248, 113, 113);
            _statusLabel.Text = message;
            Invalidate();
        }

        private async Task RunInstallAsync()
        {
            _installButton.Enabled = false;
            try
            {
                string discordDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Discord");
                if (!Directory.Exists(discordDir))
                {
                    SetProgress(0, "Discord Desktop is not installed on this PC.", Color.FromArgb(239, 68, 68));
                    _installButton.Enabled = true;
                    return;
                }

                string targetDir = _dirInput.Input.Text.Trim();
                string rendererPath = Path.Combine(targetDir, "renderer.js");
                if (!File.Exists(rendererPath))
                {
                    SetProgress(0, "Vencord not found. Install Vencord from vencord.dev/download, then retry.", Color.FromArgb(239, 68, 68));
                    try { Process.Start(new ProcessStartInfo("https://vencord.dev/download/") { UseShellExecute = true }); } catch { }
                    _installButton.Enabled = true;
                    return;
                }

                SetProgress(30, "Closing Discord...");
                await Task.Run(() =>
                {
                    foreach (var proc in Process.GetProcessesByName("Discord"))
                    {
                        try
                        {
                            if (!proc.CloseMainWindow() || !proc.WaitForExit(1500))
                                proc.Kill();
                        }
                        catch { }
                    }
                    Thread.Sleep(1000);
                });

                SetProgress(75, "Injecting AutoQuest into Vencord...");
                await Task.Run(() =>
                {
                    string raw = File.ReadAllText(rendererPath, Encoding.UTF8);
                    const string marker = "/*! For license information please see renderer.js.LEGAL.txt */";
                    int idx = raw.IndexOf(marker, StringComparison.Ordinal);
                    if (idx < 0)
                        throw new Exception("Vencord license header not found.");
                    File.Copy(rendererPath, rendererPath + ".bak", true);
                    string payload = LoadEmbeddedScript();
                    File.WriteAllText(rendererPath, raw.Substring(0, idx + marker.Length) + "\r\n" + payload, new UTF8Encoding(false));
                });

                SetProgress(100, "\u2714 Installation complete! Open Discord's Quests tab to use AutoQuest.", Color.FromArgb(74, 222, 128));
                _installDone = true;
                _installButton.Text = "Launch Discord";
                _installButton.FillColor = Color.FromArgb(22, 163, 74);
                _installButton.HoverColor = Color.FromArgb(34, 197, 94);
                _installButton.Enabled = true;
                _cancelButton.Text = "Close";
            }
            catch (Exception ex)
            {
                SetProgress(0, "Error: " + ex.Message, Color.FromArgb(239, 68, 68));
                _installButton.Enabled = true;
            }
        }

        [STAThread]
        private static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new SetupForm());
        }
    }
}
'@

[System.IO.File]::WriteAllText($csPath, $csCode, [System.Text.UTF8Encoding]::new($true))
$csc = Get-ChildItem "$env:WINDIR\Microsoft.NET\Framework64\v4*" -Filter "csc.exe" -Recurse | Select-Object -First 1
& $csc.FullName /nologo /optimize+ /target:winexe /win32icon:"$icoPath" /win32manifest:"$manifestPath" /resource:"$resPath,CWAutoQuestSetup.Resources.resources" /out:"$exePath" /r:System.dll,System.Windows.Forms.dll,System.Drawing.dll "$csPath"
if ($LASTEXITCODE -ne 0) { throw "csc.exe failed with exit code $LASTEXITCODE" }
Remove-Item $csPath, $manifestPath, $resPath -Force -ErrorAction SilentlyContinue

if (Test-Path "$base\AutoQuest-Windows") {
    Copy-Item $exePath "$base\AutoQuest-Windows\AutoQuest_Installer.exe" -Force
    Compress-Archive -Path "$base\AutoQuest-Windows\*" -DestinationPath "$base\AutoQuest-Windows.zip" -Force
}
Write-Host "[2/4] Rebuilt AutoQuest_Installer.exe & AutoQuest-Windows.zip!" -ForegroundColor Green

# 3. Update Browser Extension & repackage CW-AutoQuest-Extension.zip
$extDir = "$base\CW-AutoQuest-Extension"
if (Test-Path $extDir) {
    $webCode = [System.IO.File]::ReadAllText($jsPath, [System.Text.Encoding]::UTF8)
    $redirectHook = 'if(txt==="claim reward"||txt==="claim"){let isD=false;try{const ct=(b.closest("[class*=''quest''],[class*=''card''],article,section,li")||b.parentElement?.parentElement?.parentElement)?.innerText?.toLowerCase()||"";const aq=[...(QuestsStore?.quests?.values?.()||[])];const mq=aq.find(q=>{const n=(q?.config?.messages?.questName||q?.config?.application?.name||"").toLowerCase();return n&&ct.includes(n);});const tk=Object.keys(mq?.config?.taskConfigV2?.tasks||mq?.config?.taskConfig?.tasks||{});isD=tk.some(t=>t.includes("DESKTOP")||t.includes("ACTIVITY"))||/desktop/.test(ct);}catch{}if(isD){e.preventDefault();e.stopImmediatePropagation();if(!running){stat("OPENING APP...",100);setTimeout(()=>{if(bTxt.innerText==="OPENING APP...")stat("")},3000);}const a=document.createElement("a");a.href="discord://-/quest-home";a.style.display="none";document.body.appendChild(a);a.click();setTimeout(()=>a.remove(),500);return;}'
    $webCode = $webCode.Replace('if(txt==="claim reward"||txt==="claim"){', $redirectHook)
    [System.IO.File]::WriteAllText("$extDir\autoquest-web.js", $webCode, [System.Text.UTF8Encoding]::new($false))
    Compress-Archive -Path "$extDir\*" -DestinationPath "$base\CW-AutoQuest-Extension.zip" -Force
    Write-Host "[3/4] Updated CW-AutoQuest-Extension.zip!" -ForegroundColor Green
}

# 4. Update macOS & Linux payloads and repackage ZIPs
$j64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($jsPath))
foreach ($pair in @(
    @("$base\AutoQuest-macOS\Install-AutoQuest.command", "$base\AutoQuest-macOS", "$base\AutoQuest-macOS.zip"),
    @("$base\AutoQuest-Linux\install-autoquest.sh", "$base\AutoQuest-Linux", "$base\AutoQuest-Linux.zip")
)) {
    if (Test-Path $pair[0]) {
        $sh = [System.IO.File]::ReadAllText($pair[0], [System.Text.UTF8Encoding]::new($false))
        $sh = [regex]::Replace($sh, 'PAYLOAD_B64="[^"]*"', ("PAYLOAD_B64=`"" + $j64 + "`""), 1)
        [System.IO.File]::WriteAllText($pair[0], $sh, [System.Text.UTF8Encoding]::new($false))
        Compress-Archive -Path "$($pair[1])\*" -DestinationPath $pair[2] -Force
    }
}
Write-Host "[4/4] Updated AutoQuest-macOS.zip & AutoQuest-Linux.zip!" -ForegroundColor Green
Write-Host "`nAll 4 platform releases are rebuilt and up to date!" -ForegroundColor Cyan
if (-not $env:CI) { pause }
