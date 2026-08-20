//
//  Theme.cs
//  ShotGun Keyboard for Windows
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

using System.Drawing.Drawing2D;

namespace ShotGunKeyboard.UI;

/// <summary>
/// The small shared vocabulary that keeps the panel and the window looking
/// related, and matching the macOS build.
///
/// Light only, deliberately: Windows Forms has no real dark mode, and the
/// half-themed result — dark panels with stubbornly light combo boxes and
/// scroll bars — looks broken rather than dark.
/// </summary>
public static class Theme
{
    public static readonly Color BrandStart = Color.FromArgb(0x5C, 0x4F, 0xF5);
    public static readonly Color BrandEnd = Color.FromArgb(0xD9, 0x4F, 0xB8);

    public static readonly Color Background = Color.White;
    public static readonly Color Surface = Color.FromArgb(0xFA, 0xFA, 0xFB);
    public static readonly Color Border = Color.FromArgb(0xE2, 0xE2, 0xE7);
    public static readonly Color TextPrimary = Color.FromArgb(0x14, 0x14, 0x16);
    public static readonly Color TextSecondary = Color.FromArgb(0x6B, 0x6B, 0x76);
    public static readonly Color Success = Color.FromArgb(0x1F, 0xA9, 0x63);

    public static readonly Font Title = new("Segoe UI Semibold", 10.5f);
    public static readonly Font Heading = new("Segoe UI Semibold", 13f);
    public static readonly Font Body = new("Segoe UI", 9.5f);
    public static readonly Font Small = new("Segoe UI", 8.5f);
    public static readonly Font Mono = new("Consolas", 9f);

    public static void PaintBrandGradient(Graphics graphics, Rectangle bounds)
    {
        if (bounds.Width <= 0 || bounds.Height <= 0) return;
        using var brush = new LinearGradientBrush(bounds, BrandStart, BrandEnd, 35f);
        graphics.FillRectangle(brush, bounds);
    }

    /// <summary>Rounded rectangle path, used for cards and the accent pill.</summary>
    public static GraphicsPath RoundedRect(Rectangle bounds, int radius)
    {
        var path = new GraphicsPath();
        var diameter = radius * 2;
        if (diameter <= 0 || bounds.Width <= diameter || bounds.Height <= diameter)
        {
            path.AddRectangle(bounds);
            return path;
        }

        path.AddArc(bounds.X, bounds.Y, diameter, diameter, 180, 90);
        path.AddArc(bounds.Right - diameter, bounds.Y, diameter, diameter, 270, 90);
        path.AddArc(bounds.Right - diameter, bounds.Bottom - diameter, diameter, diameter, 0, 90);
        path.AddArc(bounds.X, bounds.Bottom - diameter, diameter, diameter, 90, 90);
        path.CloseFigure();
        return path;
    }

    /// <summary>Applies the flat accent look to a primary button.</summary>
    public static void StylePrimary(Button button)
    {
        button.FlatStyle = FlatStyle.Flat;
        button.FlatAppearance.BorderSize = 0;
        button.BackColor = BrandStart;
        button.ForeColor = Color.White;
        button.Font = Title;
        button.Cursor = Cursors.Hand;
        button.UseVisualStyleBackColor = false;
    }

    /// <summary>Applies the flat outline look to a secondary button.</summary>
    public static void StyleSecondary(Button button)
    {
        button.FlatStyle = FlatStyle.Flat;
        button.FlatAppearance.BorderSize = 1;
        button.FlatAppearance.BorderColor = Border;
        button.BackColor = Color.White;
        button.ForeColor = TextPrimary;
        button.Font = Body;
        button.Cursor = Cursors.Hand;
        button.UseVisualStyleBackColor = false;
    }
}
