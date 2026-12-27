; EVDI by EXXOS, exxosforum.co.uk - changed for EVDI since December 2026, see CHANGELOG.md. From the MagiC VDI, (C) 1990-98 Sven & Wilfried Behne. GPLv3 (LICENSE); for what was added also ADDITIONAL_TERMS.md.

BLK_MAGIC		EQU	'MBLK'

FREE_MB			EQU	1
USED_MB			EQU	2

 RSSET 0
;Memory Block
;typedef struct MB_tag
;{
MB_magic:		rs.L	1                 ;	ULONG magic;		 /* Magic, das den Block identifiziert	*/
MB_prev:		rs.L	1                 ;	struct MB_tag *prev;	 /* Zeiger auf den Vorgaenger in der Blockliste	*/
MB_next:		rs.L	1                 ;	struct MB_tag *next;	 /* Zeiger auf den Nachfolger in der Blockliste	*/
MB_mem_prev:		rs.L	1                 ;	struct MB_tag *mem_prev; /* Zeiger auf den im Speicher davorliegenden Block	*/
MB_mem_next:		rs.L	1                 ;	struct MB_tag *mem_next; /* Zeiger auf den im Speicher dahinterliegenden Block	*/
MB_len:			rs.L	1                 ;	LONG len;		 /* Laenge des folgenden Speicherbereichs	*/
MB_status:		rs.W	1                 ;	UWORD status;
;} MB;
sizeof_MB:     rs.b 0

 RSSET 0
;Memory  Pool
;typedef struct MP_tag
;{
MP_used:		rs.W	1                 ; WORD used;			/* Semaphore fuer Zugriffe auf den MP */
MP_ff_mb:		rs.B	sizeof_MB         ; MB ff_mb;			/* erster freier Block */
MP_lf_mb:		rs.B	sizeof_MB         ; MB lf_mb;			/* letzter freier Block	*/
MP_fu_mb:		rs.B	sizeof_MB         ; MB fu_mb;			/* erster benutzter Block	*/
MP_lu_mb:		rs.B	sizeof_MB         ; MB lu_mb;			/* letzter benutzter Block	*/
MP_len:			rs.L	1                 ; LONG len;			/* Laenge des Speicherbereichs	*/
MP_next:		rs.L	1                 ; struct MP_tag	*next;		/* Zeiger auf den naechsten MP	*/
;} MP;
sizeof_MP:     rs.b 0

MP_fast_used:		rs.W	1
MP_fast:		rs.L	1
MP_merged:		rs.L	1
MP_merged_size:		rs.L	1

sizeof_FMP:     rs.b 0

FIRST_MB		EQU	MP_ff_mb+MB_mem_next
LAST_MB			EQU	MP_lf_mb+MB_mem_prev

FAST_MB_SIZE	EQU	16384



