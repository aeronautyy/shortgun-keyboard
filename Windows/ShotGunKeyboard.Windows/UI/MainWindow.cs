//
//  MainWindow.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using System.Diagnostics;
using ShotGunKeyboard.Audio;
using ShotGunKeyboard.Core;

namespace ShotGunKeyboard.UI;

/// <summary>The on-demand window: sound library, settings, privacy and about.</summary>
public sealed class MainWindow : Form
{
    public enum Tab { Library = 0, Settings = 1, Privacy = 2, About = 3 }

    private static MainWindow? _instance;

    private readonly AppController _controller;
    private readonly TabControl _tabs = new();

    private readonly ListBox _packList = new();
    private readonly ListView _soundList = new();
    private readonly Label _packTitle = new();
    private readonly Label _packBlurb = new();
    private readonly Button _useButton = new();
    private readonly Button _previewButton = new();
    private readonly Button _renameButton = new();
    private readonly Button _deleteButton = new();

    private bool _updating;

    public static void ShowSingleton(AppController controller, Tab tab)
    {
        if (_instance is null || _instance.IsDisposed)
        {
            _instance = new MainWindow(controller);
            _instance.FormClosed += (_, _) => _instance = null;
        }

        _instance._tabs.SelectedIndex = (int)tab;
        _instance.RefreshAll();
        _instance.Show();
        if (_instance.WindowState == FormWindowState.Minimized)
            _instance.WindowState = FormWindowState.Normal;
        _instance.BringToFront();
        _instance.Activate();
    }

    private MainWindow(AppController controller)
    {
        _controller = controller;

        Text = "ShotGun Keyboard";
        ClientSize = new Size(920, 600);
        MinimumSize = new Size(760, 520);
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Theme.Background;
        Font = Theme.Body;
        try { Icon = Program.LoadAppIcon(); } catch { /* icon is cosmetic */ }

        _tabs.Dock = DockStyle.Fill;
        _tabs.Font = Theme.Body;
        _tabs.Padding = new Point(14, 6);

        _tabs.TabPages.Add(BuildLibraryTab());
        _tabs.TabPages.Add(BuildSettingsTab());
        _tabs.TabPages.Add(BuildPrivacyTab());
        _tabs.TabPages.Add(BuildAboutTab());
        Controls.Add(_tabs);
    }

    // ------------------------------------------------------------ library

    private TabPage BuildLibraryTab()
    {
        var page = new TabPage("Sound Library") { BackColor = Theme.Background, Padding = new Padding(12) };

        _packList.Dock = DockStyle.Left;
        _packList.Width = 230;
        _packList.Font = Theme.Body;
        _packList.BorderStyle = BorderStyle.FixedSingle;
        _packList.IntegralHeight = false;
        _packList.SelectedIndexChanged += (_, _) =>
        {
            if (_updating) return;
            RefreshSounds();
        };

        var right = new Panel { Dock = DockStyle.Fill, Padding = new Padding(14, 0, 0, 0) };

        var header = new Panel { Dock = DockStyle.Top, Height = 58 };
        _packTitle.Font = Theme.Heading;
        _packTitle.ForeColor = Theme.TextPrimary;
        _packTitle.AutoSize = true;
        _packTitle.Location = new Point(0, 4);
        _packBlurb.Font = Theme.Body;
        _packBlurb.ForeColor = Theme.TextSecondary;
        _packBlurb.AutoSize = true;
        _packBlurb.Location = new Point(0, 28);
        header.Controls.Add(_packTitle);
        header.Controls.Add(_packBlurb);

        _soundList.Dock = DockStyle.Fill;
        _soundList.View = View.Details;
        _soundList.FullRowSelect = true;
        _soundList.MultiSelect = false;
        _soundList.HideSelection = false;
        _soundList.Font = Theme.Body;
        _soundList.Columns.Add("Sound", 380);
        _soundList.Columns.Add("Length", 90, HorizontalAlignment.Right);
        _soundList.Columns.Add("", 120);
        _soundList.SelectedIndexChanged += (_, _) => UpdateLibraryButtons();
        _soundList.DoubleClick += (_, _) => UseSelectedSound();
        _soundList.Resize += (_, _) => SizeSoundColumns();

        var buttons = new FlowLayoutPanel
        {
            Dock = DockStyle.Bottom,
            AutoSize = true,
            AutoSizeMode = AutoSizeMode.GrowAndShrink,
            FlowDirection = FlowDirection.LeftToRight,
            WrapContents = true,
            Padding = new Padding(0, 12, 0, 0),
        };

        _previewButton.Text = "Preview";
        _previewButton.Size = new Size(100, 30);
        Theme.StyleSecondary(_previewButton);
        _previewButton.Click += (_, _) =>
        {
            if (SelectedSound() is { } sound) _controller.Preview(sound);
        };

        _useButton.Text = "Use this sound";
        _useButton.Size = new Size(130, 30);
        Theme.StylePrimary(_useButton);
        _useButton.Click += (_, _) => UseSelectedSound();

        var importButton = new Button { Text = "Import…", Size = new Size(100, 30) };
        Theme.StyleSecondary(importButton);
        importButton.Click += (_, _) => ImportSounds();

        _renameButton.Text = "Rename…";
        _renameButton.Size = new Size(100, 30);
        Theme.StyleSecondary(_renameButton);
        _renameButton.Click += (_, _) => RenameSelected();

        _deleteButton.Text = "Delete";
        _deleteButton.Size = new Size(90, 30);
        Theme.StyleSecondary(_deleteButton);
        _deleteButton.Click += (_, _) => DeleteSelected();

        buttons.Controls.AddRange(new Control[]
        {
            _useButton, _previewButton, importButton, _renameButton, _deleteButton,
        });

        right.Controls.Add(_soundList);
        right.Controls.Add(buttons);
        right.Controls.Add(header);

        page.Controls.Add(right);
        page.Controls.Add(_packList);
        return page;
    }

    private SoundDescriptor? SelectedSound() =>
        _soundList.SelectedItems.Count > 0
            ? _soundList.SelectedItems[0].Tag as SoundDescriptor
            : null;

    private void UseSelectedSound()
    {
        if (SelectedSound() is { } sound)
        {
            _controller.SelectAndPreview(sound);
            RefreshAll();
        }
    }

    private void ImportSounds()
    {
        using var dialog = new OpenFileDialog
        {
            Title = "Import keyboard sounds",
            Filter = SoundImporter.FileDialogFilter,
            Multiselect = true,
        };
        if (dialog.ShowDialog(this) != DialogResult.OK) return;

        var failures = _controller.ImportSounds(dialog.FileNames);
        RefreshAll();
        if (failures.Count > 0)
            MessageBox.Show(this, string.Join(Environment.NewLine, failures),
                "Some files could not be imported", MessageBoxButtons.OK, MessageBoxIcon.Warning);
    }

    private CustomSoundRecord? SelectedCustomRecord()
    {
        if (SelectedSound() is not { IsCustom: true } sound) return null;
        return _controller.Settings.CustomSounds.FirstOrDefault(r => r.Id == sound.Id);
    }

    private void RenameSelected()
    {
        if (SelectedCustomRecord() is not { } record) return;
        var name = Prompt.Show(this, "Rename sound", "New name:", record.Name);
        if (name is null) return;
        _controller.RenameCustomSound(record, name);
        RefreshAll();
    }

    private void DeleteSelected()
    {
        if (SelectedCustomRecord() is not { } record) return;
        var answer = MessageBox.Show(this, $"Delete \"{record.Name}\"? The file is removed from disk.",
            "ShotGun Keyboard", MessageBoxButtons.OKCancel, MessageBoxIcon.Warning);
        if (answer != DialogResult.OK) return;
        _controller.DeleteCustomSound(record);
        RefreshAll();
    }

    private void UpdateLibraryButtons()
    {
        var sound = SelectedSound();
        _previewButton.Enabled = sound is not null;
        _useButton.Enabled = sound is not null;
        _renameButton.Enabled = sound is { IsCustom: true };
        _deleteButton.Enabled = sound is { IsCustom: true };
    }

    private void SizeSoundColumns()
    {
        if (_soundList.Columns.Count < 3) return;

        var available = Math.Max(0, _soundList.ClientSize.Width - 6);
        const int lengthWidth = 82;
        const int statusWidth = 82;
        _soundList.Columns[1].Width = lengthWidth;
        _soundList.Columns[2].Width = statusWidth;
        _soundList.Columns[0].Width = Math.Max(120, available - lengthWidth - statusWidth);
    }

    // ----------------------------------------------------------- settings

    private CheckBox _enabledBox = new();
    private CheckBox _randomBox = new();
    private CheckBox _pitchBox = new();
    private CheckBox _modifierBox = new();
    private CheckBox _repeatBox = new();
    private CheckBox _startupBox = new();
    private TrackBar _volumeBar = new();
    private Label _volumeLabel = new();

    private TabPage BuildSettingsTab()
    {
        var page = new TabPage("Settings") { BackColor = Theme.Background };
        var content = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill,
            AutoScroll = true,
            FlowDirection = FlowDirection.TopDown,
            WrapContents = false,
            Padding = new Padding(24, 20, 24, 20),
        };
        page.Controls.Add(content);

        _enabledBox = AddCheck(content, "Keyboard sounds",
            "Play a sound on every key press, in every application.",
            v => { _controller.SetEnabled(v); RefreshAll(); });

        var volume = new Panel { AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, Width = 640 };
        var volumeTitle = new Label
        {
            Text = "Volume", Font = Theme.Title, ForeColor = Theme.TextPrimary,
            AutoSize = true, Location = new Point(0, 6),
        };
        _volumeLabel = new Label
        {
            Font = Theme.Body, ForeColor = Theme.TextSecondary, AutoSize = false,
            Size = new Size(50, 20), TextAlign = ContentAlignment.MiddleRight,
            Location = new Point(410, 6),
        };

        _volumeBar = new TrackBar
        {
            Minimum = 0, Maximum = 100, TickStyle = TickStyle.None,
            Location = new Point(-4, 28), Size = new Size(470, 36),
        };
        _volumeBar.Scroll += (_, _) =>
        {
            if (_updating) return;
            _controller.SetVolume(_volumeBar.Value / 100.0);
            _volumeLabel.Text = _volumeBar.Value + "%";
        };
        _volumeBar.MouseUp += (_, _) => { if (!_updating) _controller.PreviewCurrent(); };

        var volumeHint = new Label
        {
            Text = "This volume is separate from the Windows volume mixer and affects keyboard sounds only.",
            Font = Theme.Small, ForeColor = Theme.TextSecondary,
            AutoSize = true, MaximumSize = new Size(620, 0), Location = new Point(0, 68),
        };
        volume.Controls.AddRange(new Control[] { volumeTitle, _volumeLabel, _volumeBar, volumeHint });
        content.Controls.Add(volume);

        _randomBox = AddCheck(content, "Random mode",
            "Choose a different sound from the active pack on every key press.",
            v => { _controller.SetRandomMode(v); RefreshAll(); });

        _pitchBox = AddCheck(content, "Subtle pitch variation",
            "Slightly detunes each hit so fast typing doesn't sound like a loop.",
            v => _controller.SetPitchVariation(v));

        _modifierBox = AddCheck(content, "Sound for modifier keys",
            "Shift, Control, Alt, Windows, Caps Lock.",
            v => _controller.SetPlayForModifiers(v));

        _repeatBox = AddCheck(content, "Sound while a key repeats",
            "Off by default — holding a key would otherwise machine-gun.",
            v => _controller.SetPlayOnKeyRepeat(v));

        _startupBox = AddCheck(content, "Start with Windows",
            "Launches ShotGun Keyboard automatically when you sign in.",
            v =>
            {
                if (!_controller.SetLaunchAtLogin(v))
                    MessageBox.Show(this, "Windows would not let the startup entry be changed.",
                        "ShotGun Keyboard", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            });

        var reset = new Button { Text = "Restore defaults", Size = new Size(150, 32), Margin = new Padding(0, 10, 0, 0) };
        Theme.StyleSecondary(reset);
        reset.Click += (_, _) =>
        {
            if (MessageBox.Show(this, "Restore all settings to their defaults? Imported sounds are kept.",
                    "ShotGun Keyboard", MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK)
                return;
            _controller.ResetSettings();
            RefreshAll();
        };
        content.Controls.Add(reset);

        return page;
    }

    private CheckBox AddCheck(FlowLayoutPanel parent, string title, string description,
                              Action<bool> onChange)
    {
        var row = new Panel
        {
            AutoSize = true,
            AutoSizeMode = AutoSizeMode.GrowAndShrink,
            Width = 640,
            Margin = new Padding(0, 0, 0, 12),
        };
        var box = new CheckBox
        {
            Text = title, Font = Theme.Title, ForeColor = Theme.TextPrimary, AutoSize = true,
            Location = Point.Empty, Cursor = Cursors.Hand,
        };
        box.CheckedChanged += (_, _) => { if (!_updating) onChange(box.Checked); };

        var hint = new Label
        {
            Text = description, Font = Theme.Small, ForeColor = Theme.TextSecondary,
            AutoSize = true, MaximumSize = new Size(620, 0), Location = new Point(20, 22),
        };
        row.Controls.AddRange(new Control[] { box, hint });
        parent.Controls.Add(row);

        return box;
    }

    // ------------------------------------------------------------ privacy

    private static TabPage BuildPrivacyTab()
    {
        var page = new TabPage("Privacy") { BackColor = Theme.Background, Padding = new Padding(24, 20, 24, 20) };

        var text = new TextBox
        {
            Multiline = true,
            ReadOnly = true,
            ScrollBars = ScrollBars.Vertical,
            Dock = DockStyle.Fill,
            BorderStyle = BorderStyle.None,
            BackColor = Theme.Background,
            ForeColor = Theme.TextPrimary,
            Font = new Font("Segoe UI", 10f),
            Text = string.Join(Environment.NewLine + Environment.NewLine, new[]
            {
                "This is not a keylogger.",
                "• Key presses are never saved to disk, in any form.",
                "• Nothing is transmitted — the app makes no network connections at all.",
                "• No history, buffer or log of keyboard activity is kept.",
                "• Words and sentences are never reconstructed, counted or analysed.",
                "How it works",
                "The app installs a passive low-level keyboard hook. It always passes every "
                + "keystroke straight on to the rest of Windows, and cannot swallow, alter or "
                + "delay what you type.",
                "For each key the hook reads the virtual-key code and uses it for exactly two "
                + "decisions: whether that same key is already held down, so auto-repeat can be "
                + "suppressed, and whether it is a modifier, so the \"sound for modifier keys\" "
                + "setting can be honoured. The code is then discarded.",
                "All that survives a keystroke is a single bit saying the key is currently held — "
                + "the same thing any program can read at any time from GetAsyncKeyState, with no "
                + "permission at all. No ordering is kept and no characters are ever produced.",
                "Note: the macOS build never reads the key code at all, because macOS provides an "
                + "auto-repeat flag that Windows does not. This is the one place the two versions "
                + "differ, and it is documented rather than glossed over.",
                "Turning keyboard sounds off removes the hook entirely — the app then receives "
                + "nothing whatsoever.",
                "The whole keyboard-facing surface is one short file, Core/KeyboardHook.cs, in the "
                + "public repository. It is meant to be read.",
            }),
        };
        page.Controls.Add(text);
        return page;
    }

    // -------------------------------------------------------------- about

    private TabPage BuildAboutTab()
    {
        var page = new TabPage("About") { BackColor = Theme.Background, Padding = new Padding(24, 24, 24, 24) };

        var banner = new Panel { Dock = DockStyle.Top, Height = 96 };
        banner.Paint += (_, e) =>
        {
            using var path = Theme.RoundedRect(new Rectangle(0, 0, 96, 96), 20);
            using var brush = new System.Drawing.Drawing2D.LinearGradientBrush(
                new Rectangle(0, 0, 96, 96), Theme.BrandStart, Theme.BrandEnd, 35f);
            e.Graphics.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            e.Graphics.FillPath(brush, path);
            using var font = new Font("Segoe UI Semibold", 30f);
            e.Graphics.DrawString("K", font, Brushes.White, new PointF(24, 18));
        };
        page.Controls.Add(banner);

        var stack = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown,
            WrapContents = false, Padding = new Padding(0, 12, 0, 0),
        };

        stack.Controls.Add(new Label
        {
            Text = "ShotGun Keyboard", Font = new Font("Segoe UI Semibold", 16f),
            ForeColor = Theme.TextPrimary, AutoSize = true,
        });
        stack.Controls.Add(new Label
        {
            Text = $"Version {Program.VersionString} for Windows",
            Font = Theme.Body, ForeColor = Theme.TextSecondary, AutoSize = true,
        });
        stack.Controls.Add(new Label
        {
            Text = $"{_controller.Catalog.Packs.Count} packs · "
                 + $"{_controller.Catalog.AllSounds.Count()} sounds",
            Font = Theme.Body, ForeColor = Theme.TextSecondary, AutoSize = true,
            Margin = new Padding(0, 8, 0, 12),
        });
        stack.Controls.Add(new Label
        {
            Text = "Every built-in sound is synthesised from scratch by a script in the\n"
                 + "repository — no sampled recordings, no licensing to worry about.",
            Font = Theme.Body, ForeColor = Theme.TextSecondary, AutoSize = true,
            Margin = new Padding(0, 0, 0, 16),
        });

        stack.Controls.Add(MakeLink("View the source on GitHub",
            "https://github.com/aeronautyy/shortgun-keyboard"));
        stack.Controls.Add(MakeLink("Made by Adeel Ahsan — aeronautyy.com",
            "https://aeronautyy.com"));

        var folder = new Button { Text = "Open imported sounds folder", Size = new Size(220, 32), Margin = new Padding(0, 16, 0, 0) };
        Theme.StyleSecondary(folder);
        folder.Click += (_, _) =>
        {
            try
            {
                Process.Start(new ProcessStartInfo
                {
                    FileName = AppSettings.CustomSoundsDirectory,
                    UseShellExecute = true,
                });
            }
            catch { }
        };
        stack.Controls.Add(folder);

        page.Controls.Add(stack);
        page.Controls.SetChildIndex(banner, 0);
        return page;
    }

    private static LinkLabel MakeLink(string text, string url)
    {
        var link = new LinkLabel
        {
            Text = text, Font = Theme.Body, AutoSize = true,
            LinkColor = Theme.BrandStart, Margin = new Padding(0, 2, 0, 2),
        };
        link.LinkClicked += (_, _) =>
        {
            try { Process.Start(new ProcessStartInfo { FileName = url, UseShellExecute = true }); }
            catch { }
        };
        return link;
    }

    // ------------------------------------------------------------ refresh

    public void RefreshAll()
    {
        _updating = true;
        try
        {
            var settings = _controller.Settings;

            var selectedPackId = _controller.SelectedPack?.Id;
            _packList.Items.Clear();
            foreach (var pack in _controller.Catalog.Packs)
                _packList.Items.Add(new PackItem(pack));

            for (var i = 0; i < _packList.Items.Count; i++)
            {
                if (_packList.Items[i] is PackItem item && item.Pack.Id == selectedPackId)
                {
                    _packList.SelectedIndex = i;
                    break;
                }
            }
            if (_packList.SelectedIndex < 0 && _packList.Items.Count > 0) _packList.SelectedIndex = 0;

            _enabledBox.Checked = settings.SoundsEnabled;
            _randomBox.Checked = settings.RandomMode;
            _pitchBox.Checked = settings.PitchVariation;
            _modifierBox.Checked = settings.PlayForModifiers;
            _repeatBox.Checked = settings.PlayOnKeyRepeat;
            _startupBox.Checked = _controller.LaunchAtLogin;
            _volumeBar.Value = (int)Math.Round(settings.Volume * 100);
            _volumeLabel.Text = _volumeBar.Value + "%";
        }
        finally
        {
            _updating = false;
        }

        RefreshSounds();
    }

    private void RefreshSounds()
    {
        if (_packList.SelectedItem is not PackItem item) return;
        var pack = item.Pack;

        _packTitle.Text = pack.Name;
        _packBlurb.Text = pack.Blurb;

        _soundList.BeginUpdate();
        _soundList.Items.Clear();
        foreach (var sound in pack.Sounds)
        {
            var inUse = sound.Id == _controller.Settings.SelectedSoundId
                        && pack.Id == _controller.Settings.SelectedPackId;
            var row = new ListViewItem(new[]
            {
                sound.Name,
                $"{sound.Duration * 1000:0} ms",
                inUse ? "In use" : "",
            })
            { Tag = sound };
            if (inUse) row.Font = new Font(_soundList.Font, FontStyle.Bold);
            _soundList.Items.Add(row);
        }
        _soundList.EndUpdate();
        SizeSoundColumns();

        UpdateLibraryButtons();
    }

    private sealed record PackItem(SoundPack Pack)
    {
        public override string ToString() => $"{Pack.Name}  ({Pack.Sounds.Count})";
    }
}

/// <summary>A minimal text prompt; Windows Forms has no built-in one.</summary>
internal static class Prompt
{
    public static string? Show(IWin32Window owner, string title, string label, string initial)
    {
        using var form = new Form
        {
            Text = title,
            ClientSize = new Size(380, 132),
            FormBorderStyle = FormBorderStyle.FixedDialog,
            StartPosition = FormStartPosition.CenterParent,
            MinimizeBox = false,
            MaximizeBox = false,
            BackColor = Theme.Background,
            Font = Theme.Body,
        };

        var caption = new Label { Text = label, AutoSize = true, Location = new Point(16, 16) };
        var input = new TextBox { Text = initial, Location = new Point(16, 40), Size = new Size(348, 26) };
        var ok = new Button { Text = "Save", DialogResult = DialogResult.OK, Size = new Size(90, 30), Location = new Point(174, 82) };
        var cancel = new Button { Text = "Cancel", DialogResult = DialogResult.Cancel, Size = new Size(90, 30), Location = new Point(274, 82) };
        Theme.StylePrimary(ok);
        Theme.StyleSecondary(cancel);

        form.Controls.AddRange(new Control[] { caption, input, ok, cancel });
        form.AcceptButton = ok;
        form.CancelButton = cancel;

        return form.ShowDialog(owner) == DialogResult.OK ? input.Text : null;
    }
}
