; EVDI by EXXOS, exxosforum.co.uk - changed for EVDI since December 2026, see CHANGELOG.md. From the MagiC VDI, (C) 1990-98 Sven & Wilfried Behne. GPLv3 (LICENSE); for what was added also ADDITIONAL_TERMS.md.
                    RSSET 0
R_top:              rs.W    1                     ;   WORD    top;
R_left:             rs.W    1                     ;   WORD    left;
R_bottom:           rs.W    1                     ;   WORD    bottom;
R_right:            rs.W    1
sizeof_Rect:     rs.b 0

; MXVDI_PIXMAP/PixMap in Carbon
                    RSSET 0
PM_baseAddr:        rs.L    1                     ;   BYTE            *baseAddr;
PM_rowBytes:        rs.W    1                     ;   WORD            rowBytes;
PM_bounds:          rs.B    sizeof_Rect
PM_pmVersion:       rs.W    1                     ;   WORD            pmVersion;
PM_packType:        rs.W    1                     ;   WORD            packType;
PM_packSize:        rs.L    1                     ;   LONG            packSize;
PM_Res:             rs.L    1                     ;   Fixed           Res;
PM_vRes:            rs.L    1                     ;   Fixed           vRes;
PM_pixelType:       rs.W    1                     ;   WORD            pixelType;
PM_pixelSize:       rs.W    1                     ;   WORD            pixelSize;
PM_cmpCount:        rs.W    1                     ;   WORD            cmpCount;
PM_cmpSize:         rs.W    1                     ;   WORD            cmpSize;
PM_planeBytes:      rs.L    1                     ;   LONG            planeBytes;
PM_pmTable:         rs.L    1                     ;   CTabHandle  pmTable;
PM_pmReserved:      rs.L    1                     ;   LONG            pmReserved;
