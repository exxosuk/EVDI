; EVDI by EXXOS, exxosforum.co.uk - changed for EVDI since December 2026, see CHANGELOG.md. From the MagiC VDI, (C) 1990-98 Sven & Wilfried Behne. GPLv3 (LICENSE); for what was added also ADDITIONAL_TERMS.md.

; * define this if the screen drivers support the new setup api.
; * see comments in mxvdi.h, and keep this setting in sync.

NEW_SETUP_API EQU 0

                IFNE NEW_SETUP_API

                RSSET 0

;typedef struct VDI_DISPLAY
;{
VDISPLAY_magic:     rs.l    1                     ;   int32           magic;      /* Strukturkennung 'vdim' */
VDISPLAY_length:    rs.l    1                     ;   int32           length;     /* Strukturlaenge */
VDISPAY_format:     rs.l    1                     ;   int32           format;     /* Strukturformat (0) */
VDISPAY_reserved:   rs.l    1                     ;   int32           reserved;   /* reserviert (0) */

VDISPLAY_next:      rs.l    1                     ;   struct VDI_DISPLAY  *next;  /* Zeiger auf naechste Bildschirmbeschreibung */
VDISPLAY_id:        rs.l    1                     ;   int32           display_id; /* Monitorkennung (erstmal nur von 0 aufsteigend zaehlend) */
VDISPLAY_flags:     rs.l    1                     ;   int32           flags;      /* VDI_DISPLAY_ACTIVE */
VDISPLAY_rsvd1:     rs.l    1                     ;   int32           reserved1;  /* reserviert (0) */

VDISPLAY_hdpi:      rs.l    1                     ;   fixed           hdpi;
VDISPLAY_vdpi:      rs.l    1                     ;   fixed           vdpi;
VDISPLAY_rsvd2:     rs.l    1                     ;   int32           reserved2;  /* reserviert (0) */
VDISPLAY_rsvd3:     rs.l    1                     ;   int32           reserved3;  /* reserviert (0) */

VDISPLAY_rsvd4:     rs.l    1                     ;   int32           reserved4;  /* reserviert (0) */
VDISPLAY_rsvd5:     rs.l    1                     ;   int32           reserved5;  /* reserviert (0) */
VDISPLAY_rsvd6:     rs.l    1                     ;   int32           reserved6;  /* reserviert (0) */
VDISPLAY_rsvd7:     rs.l    1                     ;   int32           reserved7;  /* reserviert (0) */

VDISPLAY_bm:     rs.b 0                           ;   GCBITMAP    bm;             /* Beschreibung des Grafikspeichers */
                    rs.l    4                     ;   {   magic, length, format, reserved

VDISPLAY_addr:      rs.l    1                     ;       uint8           *addr;
VDISPLAY_width:     rs.l    1                     ;       int32           width;
VDISPLAY_bits:      rs.l    1                     ;       int32           bits;
VDISPLAY_px_fmt:    rs.l    1                     ;       uint32      px_format;

VDISPLAY_xmin:      rs.l    1                     ;       int32           xmin;
VDISPLAY_ymin:      rs.l    1                     ;       int32           ymin;
VDISPLAY_xmax:      rs.l    1                     ;       int32           xmax;
VDISPLAY_ymax:      rs.l    1                     ;       int32           ymax;

VDISPLAY_ctab:      rs.l    1                     ;       CTAB_REF        ctab;
VDISPLAY_itab:      rs.l    1                     ;       ITAB_REF        itab;
VDISPLAY_cspace:    rs.l    1                     ;       int32           color_space;
                    rs.l    1
;   } GCBITMAP;
;} VDI_DISPLAY;
sizeof_VDI_DISPLAY:     rs.b 0


                    RSSET 0

;typedef struct
;{
VSD_magic:          rs.l    1                     ;   int32           magic;      /* Strukturkennung 'vdii' */
VSD_length:         rs.l    1                     ;   int32           length;     /* Strukturlaenge */
VSD_format:         rs.l    1                     ;   int32           format;     /* Strukturformat (0) */
VSD_reserved:       rs.l    1                     ;   int32           reserved;   /* reserviert (0) */

VSD_displays:       rs.l    1                     ;   VDI_DISPLAY *displays;      /* Liste der angeschlossenen Monitore */
VSD_report_error:   rs.l    1                     ;   VDI_SETUP_TROUBLE *report_error;
VSD_reserved1:      rs.l    1                     ;   int32           reserved1;  /* reserviert (0) */
VSD_reserved2:      rs.l    1                     ;   int32           reserved2;  /* reserviert (0) */
;} VDI_SETUP_DATA;
sizeof_VDI_SETUP:     rs.b 0

                    ENDC
