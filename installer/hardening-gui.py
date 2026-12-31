# Grafikus indító (Python + customtkinter), magyar és angol felülettel.
# A szkripteket rendszergazdaként, külön ablakban indítja.
import ctypes
import os
from tkinter import messagebox

import customtkinter as ctk

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))

# A feliratok ékezet nélküliek, mint a projekt többi kódjában
TEXTS = {
    "hu": {
        "title": "Windows PC Biztonsagi Megerosites",
        "core": "Core Hardening (ASR + VBS)", "dns": "Quad9 + DoH beallitas",
        "usb": "USB tarolo blokkolas", "browser": "Bongeszo megerosites",
        "autoruns": "Autoruns ellenorzes", "analyze": "Log elemzes",
        "send": "Logok kuldese emailben", "full": "TELJES FOLYAMAT (Launcher)",
        "info": "Minden szkript rendszergazdakent fut!",
        "error": "Hiba", "missing": "A szkript nem talalhato: ",
        "denied": "Az inditas nem sikerult (UAC elutasitva?).",
    },
    "en": {
        "title": "Windows PC Security Hardening",
        "core": "Core Hardening (ASR + VBS)", "dns": "Quad9 + DoH setup",
        "usb": "Block USB storage", "browser": "Browser hardening",
        "autoruns": "Autoruns check", "analyze": "Analyze logs",
        "send": "E-mail the logs", "full": "FULL RUN (Launcher)",
        "info": "Every script runs as administrator!",
        "error": "Error", "missing": "Script not found: ",
        "denied": "Could not start (UAC declined?).",
    },
}

SCRIPTS = [
    ("core", "scripts/harden-windows-core.ps1"),
    ("dns", "scripts/set-quad9-doh.ps1"),
    ("usb", "scripts/usb-restriction.ps1"),
    ("browser", "scripts/browser-hardening.ps1"),
    ("autoruns", "scripts/check-autoruns.ps1"),
    ("analyze", "scripts/Analyze-IwsLogs.ps1"),
    ("send", "scripts/Send-IwsReport.ps1"),
    ("full", "Launcher.ps1"),
]


class HardeningGUI:
    def __init__(self):
        self.root = ctk.CTk()
        self.root.geometry("700x620")
        self.language = "hu"

        self.title = ctk.CTkLabel(self.root, font=ctk.CTkFont(size=20, weight="bold"))
        self.title.pack(pady=15)

        frame = ctk.CTkFrame(self.root)
        frame.pack(pady=5)
        ctk.CTkButton(frame, text="Magyar", width=80, command=lambda: self.set_language("hu")).pack(side="left", padx=5)
        ctk.CTkButton(frame, text="English", width=80, command=lambda: self.set_language("en")).pack(side="left", padx=5)

        self.buttons = {}
        for key, path in SCRIPTS:
            button = ctk.CTkButton(self.root, command=lambda p=path: self.run_script(p))
            if key == "full":
                button.configure(fg_color="green")
            button.pack(pady=7, padx=50, fill="x")
            self.buttons[key] = button

        self.info = ctk.CTkLabel(self.root, text_color="yellow")
        self.info.pack(pady=10)
        self.set_language("hu")

    def set_language(self, language):
        self.language = language
        texts = TEXTS[language]
        self.root.title(texts["title"])
        self.title.configure(text=texts["title"])
        self.info.configure(text=texts["info"])
        for key, button in self.buttons.items():
            button.configure(text=texts[key])

    def run_script(self, relative_path):
        texts = TEXTS[self.language]
        path = os.path.join(ROOT, os.path.normpath(relative_path))
        if not os.path.exists(path):
            messagebox.showerror(texts["error"], texts["missing"] + relative_path)
            return
        args = f'-NoProfile -ExecutionPolicy Bypass -NoExit -File "{path}"'
        # A "runas" UAC kérést vált ki; 32-nél nagyobb visszatérési érték a siker
        if ctypes.windll.shell32.ShellExecuteW(None, "runas", "powershell.exe", args, None, 1) <= 32:
            messagebox.showerror(texts["error"], texts["denied"])


if __name__ == "__main__":
    ctk.set_appearance_mode("dark")
    ctk.set_default_color_theme("blue")
    HardeningGUI().root.mainloop()
