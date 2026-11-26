#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
FuzeOS — Assistant de Configuration Initial (Setup Wizard OOBE)
Menu de configuration inspiré des installateurs modernes (Windows / Ubuntu)
avec personnalisation FuzeCorp, choix d'édition, gestion utilisateur et mot de passe.
"""

import sys
import os
import subprocess
import shutil

CSS_THEME = """
window {
    background-color: #0D0D12;
    color: #F0F0F5;
    font-family: 'Segoe UI', 'Ubuntu', 'DejaVu Sans', sans-serif;
}

label.title {
    font-size: 26px;
    font-weight: 800;
    color: #FFFFFF;
}

label.subtitle {
    font-size: 14px;
    color: #00E5FF;
}

label.desc {
    font-size: 13px;
    color: #A0A0B5;
}

.fuze-card {
    background-color: #161224;
    border: 2px solid #2B1D4A;
    border-radius: 12px;
    padding: 16px;
    transition: all 200ms ease;
}

.fuze-card:hover {
    border-color: #7B2CBF;
    background-color: #1F1735;
}

.fuze-card:checked, .fuze-card:selected {
    border-color: #00E5FF;
    background-color: #1C243B;
}

button.suggested-action {
    background: linear-gradient(135deg, #7B2CBF, #FF4500);
    color: #FFFFFF;
    font-weight: 700;
    font-size: 15px;
    border-radius: 8px;
    padding: 10px 24px;
    border: none;
    box-shadow: 0 4px 12px rgba(123, 44, 191, 0.4);
}

button.suggested-action:hover {
    background: linear-gradient(135deg, #9B4DDE, #FF6B35);
}

button {
    background-color: #231C38;
    color: #FFFFFF;
    border-radius: 8px;
    padding: 8px 18px;
    border: 1px solid #3F2D6B;
}

button:hover {
    background-color: #31264E;
}

entry {
    background-color: #181329;
    color: #FFFFFF;
    border: 1.5px solid #3F2D6B;
    border-radius: 8px;
    padding: 8px 12px;
    font-size: 14px;
}

entry:focus {
    border-color: #00E5FF;
    box-shadow: 0 0 8px rgba(0, 229, 255, 0.4);
}

progressbar progress {
    background: linear-gradient(90deg, #7B2CBF, #00E5FF, #FF4500);
    border-radius: 6px;
}

progressbar trough {
    background-color: #161224;
    border-radius: 6px;
    border: 1px solid #3F2D6B;
    min-height: 14px;
}
"""

try:
    import gi
    gi.require_version('Gtk', '3.0')
    from gi.repository import Gtk, Gdk, GLib
except Exception as e:
    # Fallback mode console / zenity si Gtk n'est pas disponible
    print(f"[FuzeOS Wizard] PyGObject / Gtk 3 indisponible ({e}). Mode fallback...")
    def run_fallback():
        os.system("zenity --info --title='FuzeOS Setup' --text='Bienvenue sur FuzeOS ! Configuration automatique en cours...' --width=400 2>/dev/null || true")
        os.system("/usr/local/bin/apply-edition didier 2>/dev/null || true")
        sys.exit(0)
    run_fallback()


class FuzeOSSetupWizard(Gtk.Window):
    def __init__(self):
        super().__init__(title="Configuration de FuzeOS — FuzeCorp Edition")
        self.set_default_size(880, 620)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.set_border_width(20)

        # Appliquer CSS
        css_provider = Gtk.CssProvider()
        css_provider.load_from_data(CSS_THEME.encode('utf-8'))
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(),
            css_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        # Variables d'état
        self.selected_edition = "didier"
        self.auto_login = True
        self.enable_boot_video = True
        self.install_recube = True

        # Layout Principal
        main_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        self.add(main_box)

        # En-tête avec Logo FuzeOS
        header_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        logo_icon = Gtk.Image.new_from_icon_name("fuzeos-logo", Gtk.IconSize.DND)
        header_box.pack_start(logo_icon, False, False, 0)

        title_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        h_title = Gtk.Label(label="FuzeOS — Assistant de Premier Démarrage", xalign=0)
        h_title.get_style_context().add_class("title")
        h_sub = Gtk.Label(label="Personnalisez votre système FuzeCorp en quelques étapes", xalign=0)
        h_sub.get_style_context().add_class("subtitle")
        title_box.pack_start(h_title, False, False, 0)
        title_box.pack_start(h_sub, False, False, 0)
        header_box.pack_start(title_box, True, True, 0)
        main_box.pack_start(header_box, False, False, 0)

        # Séparateur subtil
        sep = Gtk.Separator(orientation=Gtk.Orientation.HORIZONTAL)
        main_box.pack_start(sep, False, False, 0)

        # Pile de pages (Gtk.Stack)
        self.stack = Gtk.Stack()
        self.stack.set_transition_type(Gtk.StackTransitionType.SLIDE_LEFT_RIGHT)
        self.stack.set_transition_duration(300)
        main_box.pack_start(self.stack, True, True, 0)

        # Création des pages
        self.page_welcome = self._create_page_welcome()
        self.page_edition = self._create_page_edition()
        self.page_user = self._create_page_user()
        self.page_security = self._create_page_security()
        self.page_options = self._create_page_options()
        self.page_finish = self._create_page_finish()

        self.stack.add_named(self.page_welcome, "welcome")
        self.stack.add_named(self.page_edition, "edition")
        self.stack.add_named(self.page_user, "user")
        self.stack.add_named(self.page_security, "security")
        self.stack.add_named(self.page_options, "options")
        self.stack.add_named(self.page_finish, "finish")

        # Barre de navigation en bas
        self.nav_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        self.btn_back = Gtk.Button(label="◀ Précédent")
        self.btn_back.connect("clicked", self._on_back_clicked)
        self.btn_back.set_sensitive(False)

        self.btn_next = Gtk.Button(label="Suivant ▶")
        self.btn_next.get_style_context().add_class("suggested-action")
        self.btn_next.connect("clicked", self._on_next_clicked)

        self.nav_box.pack_start(self.btn_back, False, False, 0)
        self.nav_box.pack_end(self.btn_next, False, False, 0)
        main_box.pack_end(self.nav_box, False, False, 0)

        self.current_step = 0
        self.steps = ["welcome", "edition", "user", "security", "options", "finish"]

    # -------------------------------------------------------------
    # Page 1 : Bienvenue
    # -------------------------------------------------------------
    def _create_page_welcome(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=20)
        box.set_valign(Gtk.Align.CENTER)
        box.set_halign(Gtk.Align.CENTER)

        welcome_lbl = Gtk.Label()
        welcome_lbl.set_markup("<span size='xx-large' weight='bold'>Bienvenue dans FuzeOS !</span>")
        box.pack_start(welcome_lbl, False, False, 0)

        info_lbl = Gtk.Label()
        info_lbl.set_markup(
            "<span size='medium' color='#D0D0E5'>"
            "Le système d'exploitation officiel conçu pour l'univers Fuze III et la FuzeCorp.<br/><br/>"
            "Cet assistant va vous guider pour configurer :<br/>"
            "• Le choix de votre <b>Édition visuelle</b> (Didier, Fuze, Paladium, Recube)<br/>"
            "• Votre <b>compte utilisateur</b> et votre mot de passe sécurisé<br/>"
            "• Le nom de votre machine sur le réseau<br/>"
            "• Les options spéciales : <b>vidéo de boot</b>, raccourcis des chaînes et launcher Recube."
            "</span>"
        )
        info_lbl.set_justify(Gtk.Justification.CENTER)
        box.pack_start(info_lbl, False, False, 0)

        ready_lbl = Gtk.Label()
        ready_lbl.set_markup("<span color='#FF4500' weight='bold'>Cliquez sur Suivant pour commencer la personnalisation.</span>")
        box.pack_start(ready_lbl, False, False, 0)

        return box

    # -------------------------------------------------------------
    # Page 2 : Choix de l'Édition
    # -------------------------------------------------------------
    def _create_page_edition(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        
        lbl = Gtk.Label(label="Choisissez votre Édition FuzeOS", xalign=0)
        lbl.get_style_context().add_class("title")
        sub = Gtk.Label(label="Chaque édition applique un fond d'écran 4K et un jeu de couleurs sur mesure :", xalign=0)
        sub.get_style_context().add_class("desc")
        box.pack_start(lbl, False, False, 0)
        box.pack_start(sub, False, False, 0)

        grid = Gtk.Grid()
        grid.set_column_spacing(16)
        grid.set_row_spacing(16)
        grid.set_column_homogeneous(True)
        box.pack_start(grid, True, True, 0)

        editions = [
            ("didier", "🪨 Didier Edition", "Obsidienne sombre & Violet (#7B2CBF)\nLa mascotte légendaire au sourire d'acier.", 0, 0),
            ("fuze", "🎬 Fuze Edition", "Orange Paladium (#FF4500) & Noir Studio\nL'ambiance officielle des vidéos Fuze III.", 1, 0),
            ("paladium", "⛏️ Paladium Edition", "Rouge-Feu (#FF6B35) & Minerais\nTaillé pour le minage, les factions et le PvP.", 0, 1),
            ("recube", "🌐 Recube Edition", "Cyan Électrique (#00E5FF) & Bleu Nuit\nLe design futuriste du launcher unifié.", 1, 1),
        ]

        self.edition_radios = {}
        first_btn = None

        for ed_id, name, desc, col, row in editions:
            btn = Gtk.RadioButton.new_with_label_from_widget(first_btn, name)
            if first_btn is None:
                first_btn = btn
            btn.get_style_context().add_class("fuze-card")
            
            card_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
            title = Gtk.Label(label=name, xalign=0)
            title.set_markup(f"<b><span size='large'>{name}</span></b>")
            d_lbl = Gtk.Label(label=desc, xalign=0)
            d_lbl.get_style_context().add_class("desc")
            d_lbl.set_line_wrap(True)
            
            card_box.pack_start(title, False, False, 0)
            card_box.pack_start(d_lbl, False, False, 0)
            
            # Encapsuler dans un bouton cliquable
            event_box = Gtk.EventBox()
            event_box.add(card_box)
            event_box.get_style_context().add_class("fuze-card")
            
            btn.connect("toggled", self._on_edition_toggled, ed_id)
            self.edition_radios[ed_id] = btn

            container = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            container.pack_start(btn, False, False, 0)
            container.pack_start(event_box, True, True, 0)

            grid.attach(container, col, row, 1, 1)

        return box

    def _on_edition_toggled(self, btn, ed_id):
        if btn.get_active():
            self.selected_edition = ed_id

    # -------------------------------------------------------------
    # Page 3 : Compte Utilisateur & Machine
    # -------------------------------------------------------------
    def _create_page_user(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)
        
        lbl = Gtk.Label(label="Identité & Nom de l'ordinateur", xalign=0)
        lbl.get_style_context().add_class("title")
        sub = Gtk.Label(label="Configurez votre identifiant comme dans Windows ou Debian :", xalign=0)
        sub.get_style_context().add_class("desc")
        box.pack_start(lbl, False, False, 0)
        box.pack_start(sub, False, False, 0)

        grid = Gtk.Grid()
        grid.set_column_spacing(16)
        grid.set_row_spacing(14)
        box.pack_start(grid, False, False, 10)

        # Nom complet
        l1 = Gtk.Label(label="Nom complet :", xalign=0)
        self.entry_fullname = Gtk.Entry()
        self.entry_fullname.set_text("Didier")
        self.entry_fullname.set_placeholder_text("Ex: Julien Guichon ou Didier")
        grid.attach(l1, 0, 0, 1, 1)
        grid.attach(self.entry_fullname, 1, 0, 1, 1)

        # Nom d'utilisateur (login)
        l2 = Gtk.Label(label="Nom d'utilisateur (login) :", xalign=0)
        self.entry_username = Gtk.Entry()
        self.entry_username.set_text("didier")
        self.entry_username.set_placeholder_text("didier")
        grid.attach(l2, 0, 1, 1, 1)
        grid.attach(self.entry_username, 1, 1, 1, 1)

        # Nom de l'ordinateur (hostname)
        l3 = Gtk.Label(label="Nom de la machine (hostname) :", xalign=0)
        self.entry_hostname = Gtk.Entry()
        self.entry_hostname.set_text("fuzecorp-pc")
        self.entry_hostname.set_placeholder_text("fuzecorp-pc")
        grid.attach(l3, 0, 2, 1, 1)
        grid.attach(self.entry_hostname, 1, 2, 1, 1)

        tip = Gtk.Label(xalign=0)
        tip.set_markup("<span color='#00E5FF'><i>Astuce : Le compte disposera des droits d'administration 'sudo'.</i></span>")
        box.pack_start(tip, False, False, 0)

        return box

    # -------------------------------------------------------------
    # Page 4 : Sécurité & Mot de passe
    # -------------------------------------------------------------
    def _create_page_security(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)

        lbl = Gtk.Label(label="Sécurité de votre session", xalign=0)
        lbl.get_style_context().add_class("title")
        sub = Gtk.Label(label="Définissez un mot de passe pour protéger vos diamants et obsidiennes :", xalign=0)
        sub.get_style_context().add_class("desc")
        box.pack_start(lbl, False, False, 0)
        box.pack_start(sub, False, False, 0)

        grid = Gtk.Grid()
        grid.set_column_spacing(16)
        grid.set_row_spacing(14)
        box.pack_start(grid, False, False, 10)

        l1 = Gtk.Label(label="Mot de passe :", xalign=0)
        self.entry_pass = Gtk.Entry()
        self.entry_pass.set_visibility(False)
        self.entry_pass.set_text("fuzecorp")
        grid.attach(l1, 0, 0, 1, 1)
        grid.attach(self.entry_pass, 1, 0, 1, 1)

        l2 = Gtk.Label(label="Confirmer le mot de passe :", xalign=0)
        self.entry_pass2 = Gtk.Entry()
        self.entry_pass2.set_visibility(False)
        self.entry_pass2.set_text("fuzecorp")
        grid.attach(l2, 0, 1, 1, 1)
        grid.attach(self.entry_pass2, 1, 1, 1, 1)

        # Checkbox Auto-login
        self.chk_autologin = Gtk.CheckButton(label="Ouvrir la session automatiquement sans demander le mot de passe au démarrage")
        self.chk_autologin.set_active(True)
        box.pack_start(self.chk_autologin, False, False, 10)

        self.lbl_pass_error = Gtk.Label(label="", xalign=0)
        self.lbl_pass_error.get_style_context().add_class("desc")
        box.pack_start(self.lbl_pass_error, False, False, 0)

        return box

    # -------------------------------------------------------------
    # Page 5 : Options FuzeCorp & Vidéo
    # -------------------------------------------------------------
    def _create_page_options(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16)

        lbl = Gtk.Label(label="Options Spéciales FuzeCorp", xalign=0)
        lbl.get_style_context().add_class("title")
        sub = Gtk.Label(label="Activez les fonctionnalités exclusives demandées :", xalign=0)
        sub.get_style_context().add_class("desc")
        box.pack_start(lbl, False, False, 0)
        box.pack_start(sub, False, False, 0)

        # Option Vidéo de démarrage
        self.chk_video = Gtk.CheckButton(label="🎬 Jouer la vidéo d'animation FuzeOS au démarrage de la session")
        self.chk_video.set_active(True)
        box.pack_start(self.chk_video, False, False, 4)

        # Option Recube Launcher
        self.chk_recube = Gtk.CheckButton(label="🚀 Préconfigurer le Launcher Recube (Paladium / NationsGlory)")
        self.chk_recube.set_active(True)
        box.pack_start(self.chk_recube, False, False, 4)

        # Option Piège Clé USB
        self.chk_trap = Gtk.CheckButton(label="🚨 Déposer l'application piège 'Clé USB trouvée par terre' sur le bureau")
        self.chk_trap.set_active(True)
        box.pack_start(self.chk_trap, False, False, 4)

        # Option Raccourcis Chaînes
        self.chk_channels = Gtk.CheckButton(label="📺 Raccourcis directs des 4 chaînes YouTube + Reddit sur le bureau")
        self.chk_channels.set_active(True)
        box.pack_start(self.chk_channels, False, False, 4)

        return box

    # -------------------------------------------------------------
    # Page 6 : Finalisation & Application
    # -------------------------------------------------------------
    def _create_page_finish(self):
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=20)
        box.set_valign(Gtk.Align.CENTER)

        self.finish_title = Gtk.Label()
        self.finish_title.set_markup("<span size='x-large' weight='bold'>Application de votre configuration...</span>")
        box.pack_start(self.finish_title, False, False, 0)

        self.progress_bar = Gtk.ProgressBar()
        self.progress_bar.set_fraction(0.0)
        self.progress_bar.set_show_text(True)
        self.progress_bar.set_text("Préparation...")
        box.pack_start(self.progress_bar, False, False, 10)

        self.status_lbl = Gtk.Label(label="Initialisation des réglages...", xalign=0.5)
        self.status_lbl.get_style_context().add_class("desc")
        box.pack_start(self.status_lbl, False, False, 0)

        return box

    # -------------------------------------------------------------
    # Gestion de la Navigation
    # -------------------------------------------------------------
    def _on_back_clicked(self, btn):
        if self.current_step > 0:
            self.current_step -= 1
            self.stack.set_visible_child_name(self.steps[self.current_step])
            self._update_nav_buttons()

    def _on_next_clicked(self, btn):
        # Valider l'étape de sécurité
        if self.steps[self.current_step] == "security":
            p1 = self.entry_pass.get_text()
            p2 = self.entry_pass2.get_text()
            if p1 != p2:
                self.lbl_pass_error.set_markup("<span color='#FF4500'><b>Erreur : Les deux mots de passe ne correspondent pas !</b></span>")
                return
            if len(p1) < 1:
                self.lbl_pass_error.set_markup("<span color='#FF4500'><b>Veuillez saisir un mot de passe.</b></span>")
                return
            self.lbl_pass_error.set_text("")

        # Si on est à l'étape des options, la prochaine étape lance l'installation
        if self.steps[self.current_step] == "options":
            self.current_step += 1
            self.stack.set_visible_child_name("finish")
            self.btn_back.set_sensitive(False)
            self.btn_next.set_sensitive(False)
            self._run_configuration_process()
            return

        if self.current_step < len(self.steps) - 1:
            self.current_step += 1
            self.stack.set_visible_child_name(self.steps[self.current_step])
            self._update_nav_buttons()

    def _update_nav_buttons(self):
        self.btn_back.set_sensitive(self.current_step > 0 and self.steps[self.current_step] != "finish")
        if self.steps[self.current_step] == "options":
            self.btn_next.set_label("Appliquer & Lancer FuzeOS 🚀")
        else:
            self.btn_next.set_label("Suivant ▶")

    # -------------------------------------------------------------
    # Exécution des actions système
    # -------------------------------------------------------------
    def _run_configuration_process(self):
        steps_data = [
            (0.2, "Création du profil utilisateur FuzeCorp...", self._apply_user),
            (0.5, f"Application du thème ({self.selected_edition.capitalize()} Edition)...", self._apply_theme),
            (0.7, "Configuration de la vidéo de boot et des options...", self._apply_options),
            (0.9, "Validation par Didier l'obsidienne...", self._apply_final),
            (1.0, "Configuration terminée avec succès !", self._finish_all),
        ]
        self._execute_step(steps_data, 0)

    def _execute_step(self, steps_data, idx):
        if idx >= len(steps_data):
            return
        fraction, text, func = steps_data[idx]
        self.progress_bar.set_fraction(fraction)
        self.progress_bar.set_text(f"{int(fraction * 100)} %")
        self.status_lbl.set_text(text)

        try:
            func()
        except Exception as e:
            print(f"[Wizard Error] {e}")

        if idx + 1 < len(steps_data):
            GLib.timeout_add(700, self._execute_step, steps_data, idx + 1)

    def _apply_user(self):
        user = self.entry_username.get_text().strip().lower() or "didier"
        fullname = self.entry_fullname.get_text().strip() or "Didier"
        passwd = self.entry_pass.get_text()
        hostname = self.entry_hostname.get_text().strip() or "fuzecorp-pc"

        # Hostname
        os.system(f"hostnamectl set-hostname '{hostname}' 2>/dev/null || echo '{hostname}' > /etc/hostname")
        
        # User & Passwd
        os.system(f"id -u {user} &>/dev/null || useradd -m -s /bin/bash -c '{fullname}' -G sudo,adm,video,audio {user} 2>/dev/null || true")
        if passwd:
            os.system(f"echo '{user}:{passwd}' | chpasswd 2>/dev/null || true")

        # Auto-login LightDM si coché
        if self.chk_autologin.get_active():
            ldm_conf = "/etc/lightdm/lightdm.conf"
            try:
                os.makedirs("/etc/lightdm", exist_ok=True)
                with open(ldm_conf, "w") as f:
                    f.write(f"[Seat:*]\nautologin-user={user}\nautologin-user-timeout=0\n")
            except Exception:
                pass

    def _apply_theme(self):
        script = "/usr/local/bin/apply-edition"
        if os.path.exists(script):
            os.system(f"{script} {self.selected_edition} 2>/dev/null || true")

    def _apply_options(self):
        user = self.entry_username.get_text().strip().lower() or "didier"
        user_home = f"/home/{user}" if os.path.exists(f"/home/{user}") else os.path.expanduser("~")
        fuze_cfg = f"{user_home}/.config/fuzeos"
        os.makedirs(fuze_cfg, exist_ok=True)

        # Vidéo de boot
        if not self.chk_video.get_active():
            with open(f"{fuze_cfg}/boot-video-disabled", "w") as f:
                f.write("1\n")
        else:
            if os.path.exists(f"{fuze_cfg}/boot-video-disabled"):
                os.remove(f"{fuze_cfg}/boot-video-disabled")

        # Piège USB
        trap_desktop = f"{user_home}/Desktop/Cle_USB_Trouvee_Par_Terre.desktop"
        if not self.chk_trap.get_active() and os.path.exists(trap_desktop):
            os.remove(trap_desktop)

        # Flag pour ne plus relancer le wizard au prochain démarrage
        os.makedirs("/etc/fuzeos", exist_ok=True)
        with open("/etc/fuzeos/configured", "w") as f:
            f.write("1\n")

    def _apply_final(self):
        pass

    def _finish_all(self):
        self.finish_title.set_markup("<span size='xx-large' weight='bold' color='#00E5FF'>🎉 Prêt à explorer FuzeOS !</span>")
        self.status_lbl.set_markup("<b>Tout est configuré aux normes de la FuzeCorp. Didier valide. ⛏</b>")
        self.btn_next.set_label("Accéder au Bureau FuzeOS")
        self.btn_next.set_sensitive(True)
        self.btn_next.disconnect_by_func(self._on_next_clicked)
        self.btn_next.connect("clicked", lambda b: Gtk.main_quit())


def main():
    # Si le système est déjà configuré et qu'on ne force pas l'affichage
    if os.path.exists("/etc/fuzeos/configured") and "--force" not in sys.argv:
        print("[FuzeOS Setup] Système déjà configuré. Utilisez --force pour réouvrir l'assistant.")
        return

    win = FuzeOSSetupWizard()
    win.connect("destroy", Gtk.main_quit)
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
