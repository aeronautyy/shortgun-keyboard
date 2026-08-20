//
//  TrayContext.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using ShotGunKeyboard.Audio;
using ShotGunKeyboard.Core;

namespace ShotGunKeyboard.UI;

/// <summary>
/// Keeps the app alive in the notification area with no main window, which is
/// the Windows equivalent of the macOS menu bar behaviour.
/// </summary>
public sealed class TrayContext : ApplicationContext
{
    private readonly AppController _controller;
    private readonly NotifyIcon _tray;
    private readonly PanelForm _panel;

    private readonly ToolStripMenuItem _enabledItem = new("Keyboard sounds");
    private readonly ToolStripMenuItem _soundItem = new("Sound");
    private readonly ToolStripMenuItem _randomItem = new("Random mode");
    private readonly ToolStripMenuItem _startupItem = new("Start with Windows");

    public TrayContext(AppController controller)
    {
        _controller = controller;
        _panel = new PanelForm(controller);

        _tray = new NotifyIcon
        {
            Icon = Program.LoadAppIcon(),
            Text = "ShotGun Keyboard",
            Visible = true,
            ContextMenuStrip = BuildMenu(),
        };

        // Left click shows the panel; right click gets the menu automatically.
        _tray.MouseClick += (_, e) =>
        {
            if (e.Button != MouseButtons.Left) return;
            if (_panel.Visible) _panel.Hide();
            else _panel.ShowNearTray();
        };
        _tray.DoubleClick += (_, _) => MainWindow.ShowSingleton(_controller, MainWindow.Tab.Library);

        _controller.Changed += OnControllerChanged;
        RefreshMenu();
    }

    private ContextMenuStrip BuildMenu()
    {
        var menu = new ContextMenuStrip { Font = Theme.Body };

        _enabledItem.CheckOnClick = true;
        _enabledItem.Click += (_, _) => _controller.SetEnabled(_enabledItem.Checked);

        _randomItem.CheckOnClick = true;
        _randomItem.Click += (_, _) => _controller.SetRandomMode(_randomItem.Checked);

        _startupItem.CheckOnClick = true;
        _startupItem.Click += (_, _) =>
        {
            if (!_controller.SetLaunchAtLogin(_startupItem.Checked))
            {
                MessageBox.Show("Windows would not let the startup entry be changed.",
                    "ShotGun Keyboard", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                RefreshMenu();
            }
        };

        var library = new ToolStripMenuItem("Sound library…");
        library.Click += (_, _) => MainWindow.ShowSingleton(_controller, MainWindow.Tab.Library);

        var settings = new ToolStripMenuItem("Settings…");
        settings.Click += (_, _) => MainWindow.ShowSingleton(_controller, MainWindow.Tab.Settings);

        var quit = new ToolStripMenuItem("Quit");
        quit.Click += (_, _) => Application.Exit();

        menu.Items.Add(_enabledItem);
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(_soundItem);
        menu.Items.Add(_randomItem);
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(library);
        menu.Items.Add(settings);
        menu.Items.Add(_startupItem);
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add(quit);

        menu.Opening += (_, _) => RefreshMenu();
        return menu;
    }

    private void OnControllerChanged()
    {
        if (_tray.ContextMenuStrip is { } menu && menu.InvokeRequired)
        {
            menu.BeginInvoke(RefreshMenu);
            return;
        }
        RefreshMenu();
    }

    private void RefreshMenu()
    {
        var settings = _controller.Settings;

        _enabledItem.Checked = settings.SoundsEnabled;
        _randomItem.Checked = settings.RandomMode;
        _startupItem.Checked = _controller.LaunchAtLogin;

        // Tooltip text is capped at 63 characters by the shell.
        var tip = $"ShotGun Keyboard — {_controller.StatusText}";
        _tray.Text = tip.Length > 62 ? tip[..62] : tip;

        RebuildSoundMenu();
    }

    /// <summary>Nested pack → sound menus, so the whole library is reachable from the tray.</summary>
    private void RebuildSoundMenu()
    {
        _soundItem.DropDownItems.Clear();

        foreach (var pack in _controller.Catalog.Packs)
        {
            var packItem = new ToolStripMenuItem(pack.Name)
            {
                Checked = pack.Id == _controller.Settings.SelectedPackId,
            };

            foreach (var sound in pack.Sounds)
            {
                var captured = sound;
                var soundEntry = new ToolStripMenuItem(sound.Name)
                {
                    Checked = sound.Id == _controller.Settings.SelectedSoundId
                              && pack.Id == _controller.Settings.SelectedPackId,
                };
                soundEntry.Click += (_, _) => _controller.SelectAndPreview(captured);
                packItem.DropDownItems.Add(soundEntry);
            }

            _soundItem.DropDownItems.Add(packItem);
        }
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            _controller.Changed -= OnControllerChanged;
            _tray.Visible = false;
            _tray.Dispose();
            _panel.Dispose();
        }
        base.Dispose(disposing);
    }
}
