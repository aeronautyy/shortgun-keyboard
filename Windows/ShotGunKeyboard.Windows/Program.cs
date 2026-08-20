//
//  Program.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using System.Reflection;
using ShotGunKeyboard.Core;
using ShotGunKeyboard.UI;

namespace ShotGunKeyboard;

internal static class Program
{
    public const string VersionString = "1.0.1";

    private static Mutex? _singleInstance;
    private static AppController? _controller;

    [STAThread]
    private static void Main()
    {
        // One instance only: two keyboard hooks would double every sound.
        _singleInstance = new Mutex(initiallyOwned: true,
            @"Global\ShotGunKeyboard.SingleInstance", out var isFirst);
        if (!isFirst)
        {
            MessageBox.Show("ShotGun Keyboard is already running. Look for it in the "
                          + "notification area, next to the clock.",
                "ShotGun Keyboard", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return;
        }

        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        try { Application.SetHighDpiMode(HighDpiMode.PerMonitorV2); } catch { }

        // A silent crash in a tray app looks exactly like "it did not start",
        // so anything unhandled is reported rather than swallowed.
        Application.ThreadException += (_, e) => ReportFatal(e.Exception);
        AppDomain.CurrentDomain.UnhandledException += (_, e) => ReportFatal(e.ExceptionObject as Exception);

        try
        {
            _controller = new AppController();
            _controller.Bootstrap();

            Application.ApplicationExit += (_, _) => _controller?.Shutdown();

            var context = new TrayContext(_controller);

            if (_controller.Settings.IsFirstLaunch)
                MainWindow.ShowSingleton(_controller, MainWindow.Tab.Library);

            Application.Run(context);
        }
        catch (Exception ex)
        {
            ReportFatal(ex);
        }
        finally
        {
            _controller?.Dispose();
            _singleInstance?.ReleaseMutex();
        }
    }

    private static void ReportFatal(Exception? exception)
    {
        var message = exception?.ToString() ?? "Unknown error.";
        try
        {
            var log = Path.Combine(AppSettings.DataDirectory, "crash.log");
            File.AppendAllText(log, $"{DateTime.Now:u}{Environment.NewLine}{message}{Environment.NewLine}{Environment.NewLine}");
            MessageBox.Show(
                "ShotGun Keyboard hit an unexpected problem and needs to close.\n\n"
                + message.Split(Environment.NewLine)[0]
                + $"\n\nDetails were written to:\n{log}",
                "ShotGun Keyboard", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
        catch
        {
            // Nothing further can be done.
        }
    }

    /// <summary>Loads the multi-resolution icon embedded in the executable.</summary>
    public static Icon LoadAppIcon()
    {
        var assembly = Assembly.GetExecutingAssembly();
        foreach (var name in assembly.GetManifestResourceNames())
        {
            if (!name.EndsWith("app.ico", StringComparison.OrdinalIgnoreCase)) continue;
            using var stream = assembly.GetManifestResourceStream(name);
            if (stream is not null) return new Icon(stream);
        }
        return SystemIcons.Application;
    }
}
