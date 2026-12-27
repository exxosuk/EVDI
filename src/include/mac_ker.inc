; EVDI by EXXOS, exxosforum.co.uk - changed for EVDI since December 2026, see CHANGELOG.md. From the MagiC VDI, (C) 1990-98 Sven & Wilfried Behne. GPLv3 (LICENSE); for what was added also ADDITIONAL_TERMS.md.
                    RSSET 0

MacSys_magic:       rs.L 1                        ; ist 'MagC'
MacSys_syshdr:      rs.L 1                        ; Adresse des Atari-Syshdr
MacSys_keytabs:     rs.L 1                        ; 5*128 Bytes fuer Tastaturtabellen
MacSys_ver:         rs.L 1                        ; Version
MacSys_cpu:         rs.W 1                        ; CPU (30=68030, 40=68040)
MacSys_fpu:         rs.W 1                        ; FPU (0=nix,4=68881,6=68882,8=68040)
MacSys_boot_sp:     rs.L 1                        ; sp fuers Booten
MacSys_biosinit:    rs.L 1                        ; nach Initialisierung aufrufen
MacSys_pixmap:      rs.L 1                        ; Daten fuers VDI
MacSys_offs_32k:    rs.L 1                        ; Adressenoffset fuer erste 32k im MAC
MacSys_a5:          rs.L 1                        ; globales Register a5 fuer Mac-Programm
MacSys_tasksw:      rs.L 1                        ; != NULL, wenn Taskswitch erforderlich
MacSys_gettime:     rs.L 1                        ; Datum und Uhrzeit ermitteln
MacSys_bombs:       rs.L 1                        ; Atari-Routine, wird vom MAC aufgerufen
MacSys_syshalt:     rs.L 1                        ; "System halted", String in a0
MacSys_coldboot:    rs.L 1
MacSys_debugout:    rs.L 1                        ; fuers Debugging
MacSys_prtis:       rs.L 1                        ;    Fuer Drucker (PRT)
MacSys_prtos:       rs.L 1
MacSys_prtin:       rs.L 1
MacSys_prtout:      rs.L 1
MacSys_serconf:     rs.L 1                        ;    Rsconf fuer ser1
MacSys_seris:       rs.L 1                        ;    Fuer ser1 (AUX)
MacSys_seros:       rs.L 1
MacSys_serin:       rs.L 1
MacSys_serout:      rs.L 1
MacSys_xfs:         rs.L 1                        ; Routinen fuer das XFS
MacSys_xfs_dev:     rs.L 1                        ;  Zugehoeriger Dateitreiber
MacSys_set_physbase: rs.L 1                       ; Bildschirmadresse bei Setscreen umsetzen (a0 zeigt auf den Stack von Setscreen())
MacSys_VsetRGB:     rs.L 1                        ; Farbe setzen (a0 zeigt auf den Stack bei VsetRGB())
MacSys_VgetRGB:     rs.L 1                        ; Farbe ergragen (a0 zeigt auf den Stack bei VgetRGB())
MacSys_error:       rs.L 1                        ; Fehlermeldung in d0.l an das Mac-System zurueckgeben

;Fehlermeldungen bei MacSys_error:
;-1: nicht unterstuetzte Grafikaufloesung => kein VDI-Treiber
