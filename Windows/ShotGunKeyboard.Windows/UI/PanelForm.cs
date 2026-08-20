//
//  PanelForm.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using ShotGunKeyboard.Audio;
using ShotGunKeyboard.Core;

namespace ShotGunKeyboard.UI;

/// <summary>
/// The compact interface shown when the tray icon is clicked — the Windows
/// counterpart of the macOS menu bar panel.
/// </summary>
public sealed class PanelForm : Form
{
    private readonly AppController _controller;

    private readonly Panel _header = new();
    private readonly Label _title = new();
    private readonly Label _status = new();
    private readonly CheckBox _master = new();

    private readonly ComboBox _packs = new();
    private readonly ComboBox _sounds = new();
    private readonly CheckBox _random = new();
    private readonly TrackBar _volume = new();
    private readonly Label _volumeValue = new();
    private readonly CheckBox _launch = new();
    private readonly Label _audioWarning = new();

    private bool _updating;

    public PanelForm(AppController controller)
    {
        _controller = controller;

        FormBorderStyle = FormBorderStyle.None;
        ShowInTaskbar = false;
        StartPosition = FormStartPosition.Manual;
        BackColor = Theme.Background;
        ClientSize = new Size(360, 486);
        KeyPreview = true;

        BuildHeader();
        BuildBody();

        Deactivate += (_, _) => Hide();
        KeyDown += (_, e) => { if (e.KeyCode == Keys.Escape) Hide(); };
    }

    /// <summary>A one-pixel border, since the form is borderless.</summary>
    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        using var pen = new Pen(Theme.Border);
        e.Graphics.DrawRectangle(pen, 0, 0, ClientSize.Width - 1, ClientSize.Height - 1);
    }

    private void BuildHeader()
    {
        _header.Dock = DockStyle.Top;
        _header.Height = 72;
        _header.Paint += (_, e) => Theme.PaintBrandGradient(e.Graphics, _header.ClientRectangle);

        _title.Text = "Keyboard Sounds";
        _title.Font = new Font("Segoe UI Semibold", 12f);
        _title.ForeColor = Color.White;
        _title.BackColor = Color.Transparent;
        _title.AutoSize = true;
        _title.Location = new Point(18, 16);

        _status.Font = Theme.Small;
        _status.ForeColor = Color.FromArgb(230, 255, 255, 255);
        _status.BackColor = Color.Transparent;
        _status.AutoSize = true;
        _status.Location = new Point(20, 42);

        _master.Appearance = Appearance.Button;
        _master.FlatStyle = FlatStyle.Flat;
        _master.FlatAppearance.BorderSize = 0;
        _master.Size = new Size(66, 30);
        _master.Location = new Point(_header.Width - 84, 21);
        _master.Anchor = AnchorStyles.Top | AnchorStyles.Right;
        _master.TextAlign = ContentAlignment.MiddleCenter;
        _master.Font = Theme.Title;
        _master.Cursor = Cursors.Hand;
        _master.CheckedChanged += (_, _) =>
        {
            if (_updating) return;
            _controller.SetEnabled(_master.Checked);
            Refresh();
        };

        _header.Controls.Add(_title);
        _header.Controls.Add(_status);
        _header.Controls.Add(_master);
        Controls.Add(_header);
    }

    private void BuildBody()
    {
        // Reserve the warning row even when it is hidden. Without that space an
        // unavailable audio device puts the warning directly on top of "Sound pack".
        var y = 126;

        _audioWarning.Font = Theme.Small;
        _audioWarning.ForeColor = Color.FromArgb(0xC2, 0x5E, 0x00);
        _audioWarning.AutoSize = false;
        _audioWarning.Size = new Size(324, 32);
        _audioWarning.Location = new Point(18, 90);
        _audioWarning.Visible = false;
        Controls.Add(_audioWarning);

        Controls.Add(MakeLabel("Sound pack", 18, y));
        _packs.DropDownStyle = ComboBoxStyle.DropDownList;
        _packs.Location = new Point(140, y - 4);
        _packs.Size = new Size(202, 26);
        _packs.Font = Theme.Body;
        _packs.SelectedIndexChanged += (_, _) =>
        {
            if (_updating || _packs.SelectedItem is not ComboItem item) return;
            _controller.SelectPack(item.Id);
            Refresh();
        };
        Controls.Add(_packs);
        y += 38;

        Controls.Add(MakeLabel("Sound", 18, y));
        _sounds.DropDownStyle = ComboBoxStyle.DropDownList;
        _sounds.Location = new Point(140, y - 4);
        _sounds.Size = new Size(202, 26);
        _sounds.Font = Theme.Body;
        _sounds.SelectedIndexChanged += (_, _) =>
        {
            if (_updating || _sounds.SelectedItem is not ComboItem item) return;
            _controller.SelectSound(item.Id);
            _controller.PreviewCurrent();
            Refresh();
        };
        Controls.Add(_sounds);
        y += 42;

        _random.Text = "Random sound from the pack on every key";
        _random.Font = Theme.Body;
        _random.ForeColor = Theme.TextPrimary;
        _random.AutoSize = true;
        _random.Location = new Point(18, y);
        _random.Cursor = Cursors.Hand;
        _random.CheckedChanged += (_, _) =>
        {
            if (_updating) return;
            _controller.SetRandomMode(_random.Checked);
            Refresh();
        };
        Controls.Add(_random);
        y += 34;

        Controls.Add(MakeLabel("Volume", 18, y + 4));
        _volumeValue.Font = Theme.Small;
        _volumeValue.ForeColor = Theme.TextSecondary;
        _volumeValue.AutoSize = false;
        _volumeValue.Size = new Size(44, 18);
        _volumeValue.TextAlign = ContentAlignment.MiddleRight;
        _volumeValue.Location = new Point(298, y + 4);
        Controls.Add(_volumeValue);
        y += 24;

        _volume.Minimum = 0;
        _volume.Maximum = 100;
        _volume.TickStyle = TickStyle.None;
        _volume.Location = new Point(14, y);
        _volume.Size = new Size(330, 34);
        _volume.Scroll += (_, _) =>
        {
            if (_updating) return;
            _controller.SetVolume(_volume.Value / 100.0);
            _volumeValue.Text = _volume.Value + "%";
        };
        _volume.MouseUp += (_, _) => { if (!_updating) _controller.PreviewCurrent(); };
        Controls.Add(_volume);
        y += 44;

        Controls.Add(MakeSeparator(y));
        y += 12;

        var library = MakeAction("Choose sound…", 18, y);
        library.Click += (_, _) => { Hide(); MainWindow.ShowSingleton(_controller, MainWindow.Tab.Library); };
        Controls.Add(library);
        y += 36;

        var import = MakeAction("Import custom sound…", 18, y);
        import.Click += (_, _) => { Hide(); ImportSounds(); };
        Controls.Add(import);
        y += 40;

        _launch.Text = "Start with Windows";
        _launch.Font = Theme.Body;
        _launch.ForeColor = Theme.TextPrimary;
        _launch.AutoSize = true;
        _launch.Location = new Point(18, y);
        _launch.Cursor = Cursors.Hand;
        _launch.CheckedChanged += (_, _) =>
        {
            if (_updating) return;
            if (!_controller.SetLaunchAtLogin(_launch.Checked))
                MessageBox.Show(this, "Windows would not let the startup entry be changed.",
                    "ShotGun Keyboard", MessageBoxButtons.OK, MessageBoxIcon.Warning);
        };
        Controls.Add(_launch);
        y += 34;

        Controls.Add(MakeSeparator(y));
        y += 10;

        var settings = MakeAction("Settings", 18, y);
        settings.Click += (_, _) => { Hide(); MainWindow.ShowSingleton(_controller, MainWindow.Tab.Settings); };
        Controls.Add(settings);

        var quit = MakeAction("Quit", 250, y);
        quit.Size = new Size(92, 28);
        quit.TextAlign = ContentAlignment.MiddleRight;
        quit.Click += (_, _) => Application.Exit();
        Controls.Add(quit);
    }

    private void ImportSounds()
    {
        using var dialog = new OpenFileDialog
        {
            Title = "Import keyboard sounds",
            Filter = SoundImporter.FileDialogFilter,
            Multiselect = true,
        };
        if (dialog.ShowDialog() != DialogResult.OK) return;

        var failures = _controller.ImportSounds(dialog.FileNames);
        if (failures.Count > 0)
            MessageBox.Show(string.Join(Environment.NewLine, failures),
                "Some files could not be imported", MessageBoxButtons.OK, MessageBoxIcon.Warning);
    }

    // ------------------------------------------------------------ helpers

    private sealed record ComboItem(string Id, string Label)
    {
        public override string ToString() => Label;
    }

    private static Label MakeLabel(string text, int x, int y) => new()
    {
        Text = text,
        Font = Theme.Body,
        ForeColor = Theme.TextPrimary,
        AutoSize = true,
        Location = new Point(x, y),
    };

    private static Panel MakeSeparator(int y) => new()
    {
        BackColor = Theme.Border,
        Location = new Point(14, y),
        Size = new Size(332, 1),
    };

    private static Label MakeAction(string text, int x, int y) => new()
    {
        Text = text,
        Font = Theme.Body,
        ForeColor = Theme.TextPrimary,
        AutoSize = false,
        Size = new Size(220, 28),
        TextAlign = ContentAlignment.MiddleLeft,
        Location = new Point(x, y),
        Cursor = Cursors.Hand,
    };

    // ------------------------------------------------------------ refresh

    public new void Refresh()
    {
        _updating = true;
        try
        {
            var settings = _controller.Settings;

            _master.Checked = settings.SoundsEnabled;
            _master.Text = settings.SoundsEnabled ? "On" : "Off";
            _master.BackColor = settings.SoundsEnabled
                ? Color.FromArgb(255, 255, 255)
                : Color.FromArgb(90, 255, 255, 255);
            _master.ForeColor = settings.SoundsEnabled ? Theme.BrandStart : Color.White;
            _status.Text = _controller.StatusText + " · " + _controller.CurrentSoundLabel;

            _packs.Items.Clear();
            foreach (var pack in _controller.Catalog.Packs)
                _packs.Items.Add(new ComboItem(pack.Id, pack.Name));
            SelectComboItem(_packs, settings.SelectedPackId);

            _sounds.Items.Clear();
            foreach (var sound in _controller.SelectedPack?.Sounds ?? Array.Empty<SoundDescriptor>())
                _sounds.Items.Add(new ComboItem(sound.Id, sound.Name));
            SelectComboItem(_sounds, settings.SelectedSoundId);
            _sounds.Enabled = !settings.RandomMode;

            _random.Checked = settings.RandomMode;
            _volume.Value = (int)Math.Round(settings.Volume * 100);
            _volumeValue.Text = _volume.Value + "%";
            _launch.Checked = _controller.LaunchAtLogin;

            var error = _controller.AudioError;
            _audioWarning.Visible = error is not null;
            _audioWarning.Text = error is null ? "" : "No audio output available: " + error;
        }
        finally
        {
            _updating = false;
        }
        base.Refresh();
    }

    private static void SelectComboItem(ComboBox combo, string id)
    {
        for (var i = 0; i < combo.Items.Count; i++)
        {
            if (combo.Items[i] is ComboItem item && item.Id == id)
            {
                combo.SelectedIndex = i;
                return;
            }
        }
        if (combo.Items.Count > 0) combo.SelectedIndex = 0;
    }

    /// <summary>Pops the panel up near the notification area and focuses it.</summary>
    public void ShowNearTray()
    {
        Refresh();

        var screen = Screen.FromPoint(Cursor.Position).WorkingArea;
        var x = screen.Right - Width - 12;
        var y = screen.Bottom - Height - 12;
        Location = new Point(Math.Max(screen.Left, x), Math.Max(screen.Top, y));

        Show();
        BringToFront();
        Activate();
    }
}
