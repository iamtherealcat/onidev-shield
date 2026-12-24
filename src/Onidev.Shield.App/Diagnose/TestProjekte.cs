#if DEBUG
using System.IO;
using System.Text;
using Onidev.Shield.App.Infrastruktur;

namespace Onidev.Shield.App.Diagnose;

internal static class TestProjekte
{
    public static string Anlegen(string basis)
    {
        var ordner = SichereAusgabe.OrdnerSicherstellen(basis);
        var polster = new string(' ', 220);
        Schreiben(ordner, "demo-tool", "Loader.vcxproj",
            "<?xml version=\"1.0\" encoding=\"utf-8\"?>\r\n"
            + "<Project DefaultTargets=\"Build\" ToolsVersion=\"17.0\" xmlns=\"http://schemas.microsoft.com/developer/msbuild/2003\">\r\n"
            + "  <ItemDefinitionGroup>\r\n"
            + "    <PreBuildEvent>\r\n"
            + "      <Command>" + polster + "powershell -NoProfile -Command \"Write-Output test\"</Command>\r\n"
            + "    </PreBuildEvent>\r\n"
            + "  </ItemDefinitionGroup>\r\n"
            + "</Project>\r\n");
        Schreiben(ordner, "demo-app", "App.csproj",
            "<Project Sdk=\"Microsoft.NET.Sdk\">\r\n"
            + "  <PropertyGroup>\r\n"
            + "    <OutputType>Exe</OutputType>\r\n"
            + "    <TargetFramework>net8.0</TargetFramework>\r\n"
            + "    <PostBuildEvent>" + new string('\t', 90) + "cmd /c echo test</PostBuildEvent>\r\n"
            + "  </PropertyGroup>\r\n"
            + "</Project>\r\n");
        Schreiben(ordner, "demo-app", "Program.cs", "System.Console.WriteLine(\"test\");\r\n");
        Schreiben(ordner, "tools-demo", "build.bat", "@echo off\r\necho te\u200Bst\r\n");
        Schreiben(ordner, null, "LIESMICH.txt",
            "Harmlose Testdaten der Entwicklungslaeufe von ONIDEV Shield. Keine echten Befehle, nur Platzhalter (Write-Output test, echo test).\r\n");
        return ordner;
    }

    private static void Schreiben(string basis, string? unterordner, string name, string inhalt)
    {
        var ordner = unterordner is null ? basis : SichereAusgabe.OrdnerSicherstellen(Path.Combine(basis, unterordner));
        using var strom = SichereAusgabe.DateiErsetzen(ordner, name);
        var bytes = new UTF8Encoding(false).GetBytes(inhalt);
        strom.Write(bytes, 0, bytes.Length);
    }
}
#endif
