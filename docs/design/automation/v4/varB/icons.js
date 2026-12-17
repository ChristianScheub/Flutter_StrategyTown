const P={
 loop:'<path d="M4 12a8 8 0 0 1 14-5l2 2M20 12a8 8 0 0 1-14 5l-2-2M20 4v5h-5M4 20v-5h5"/>',
 person:'<circle cx="12" cy="8" r="3.5"/><path d="M5 20c0-4 3-6 7-6s7 2 7 6"/>',
 workers:'<circle cx="10" cy="8" r="3.3"/><path d="M3.500 20c0-4 2.800-6 6.500-6 1.500 0 2.800.3 3.800 1M18 12v1.500M18 19v1.500M14.500 16h1.500M20 16h1.500M15.500 13.500l1 1M20.500 17.500l1 1M20.500 14.500l-1 1M15.500 18.500l1-1"/><circle cx="18" cy="16" r="1.800"/>',
 up:'<path d="M6 11l6-6 6 6M6 19l6-6 6 6"/>',
 hammer:'<path d="M13.500 4.500l6 6-2.500 2.500-6-6zM11 9.500L4 16.500l3.500 3.500 7-7"/>',
 swords:'<path d="M4 4l9 9M20 4l-9 9M4 20l3-3M20 20l-3-3M6.500 14.500l3 3M17.500 14.500l-3 3"/>',
 flask:'<path d="M9 3h6M10 3v6l-5 9a2 2 0 0 0 2 3h10a2 2 0 0 0 2-3l-5-9V3M8 15h8"/>',
 pause:'<circle cx="12" cy="12" r="9"/><path d="M10 8.500v7M14 8.500v7"/>',
 chev:'<path d="M9 5l7 7-7 7"/>',
 plus:'<path d="M12 5v14M5 12h14"/>',
 grip:'<circle cx="9" cy="7" r="1.300"/><circle cx="15" cy="7" r="1.300"/><circle cx="9" cy="12" r="1.300"/><circle cx="15" cy="12" r="1.300"/><circle cx="9" cy="17" r="1.300"/><circle cx="15" cy="17" r="1.300"/>',
 check:'<circle cx="12" cy="12" r="9"/><path d="M8 12.500l2.700 2.700L16 9.500"/>',
 info:'<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8v.5"/>',
 tower:'<path d="M6 21V8h12v13M6 8V4h3v2h2V4h2v2h2V4h3v4M10 21v-5h4v5"/>',
 wall:'<path d="M3 6h18v12H3zM3 12h18M9 6v6M15 12v6M6 12v6M18 6v6"/>',
 book:'<path d="M4 5h6a2 2 0 0 1 2 2v12a2 2 0 0 0-2-2H4zM20 5h-6a2 2 0 0 0-2 2v12a2 2 0 0 1 2-2h6z"/>',
 uni:'<path d="M2 9l10-5 10 5-10 5zM6 11.500v4.500c3 2.200 9 2.200 12 0v-4.500"/>',
 market:'<path d="M4 9l1.500-5h13L20 9M4 9v11h16V9M4 9c0 2.200 4 2.200 4 0 0 2.200 4 2.200 4 0 0 2.200 4 2.200 4 0 0 2.200 4 2.200 4 0"/>',
 saw:'<circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="1.500"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.600 5.600l2 2M16.400 16.400l2 2M5.600 18.400l2-2M16.400 7.600l2-2"/>',
 mill:'<path d="M12 11l-6-5M12 11l6-5M12 11l-5 6M12 11l5 6M12 11V21M9 21h6"/>',
 lodge:'<path d="M3 20h18M5 20v-6l7-5 7 5v6M10 20v-4h4v4"/>',
 fort:'<path d="M3 21V7h3v2h2V7h2v2h4V7h2v2h2V7h3v14zM10 21v-5h4v5"/>',
 anchor:'<circle cx="12" cy="5" r="1.800"/><path d="M12 7v14M8 11h8M4 14c0 4 3.500 6 8 6s8-2 8-6"/>',
 plane:'<path d="M3 12l18-8-6 16-3-6z"/>',
 flak:'<path d="M7 21V12h10v9M5 12l2-4h10l2 4M12 8V3M9 3h6"/>',
 shield:'<path d="M12 3l8 3v6c0 4.500-3.200 7.800-8 9-4.800-1.200-8-4.500-8-9V6z"/>',
 bow:'<path d="M6 4c9 4 9 12 0 16M6 4v16M6 12h14M17 9l3 3-3 3"/>',
 house:'<path d="M4 11l8-7 8 7M6 10v10h12V10M12 13v4M10 15h4"/>',
 flag:'<path d="M6 21V4M6 5h12l-3 4 3 4H6"/>',
 ram:'<path d="M3 13h14M17 8v10M20 10v6M6 13v4M12 13v4"/>',
 cannon:'<circle cx="8" cy="15" r="3"/><path d="M10.500 13l9-6M3 19h10"/>',
 horse:'<path d="M4 18l4-7 4 3 3-6 5 4M4 18h5"/>',
 farmer:'<path d="M12 22V9M12 9c-2-1-3-3-3-6 2 1 3 3 3 6zM12 9c2-1 3-3 3-6-2 1-3 3-3 6zM12 15c-2-.5-4-2-4-5 2 .5 4 2 4 5zM12 15c2-.5 4-2 4-5-2 .5-4 2-4 5z"/>',
 lumber:'<path d="M6 21L16 6"/><path d="M12.500 8.500C11 5 14 3 18 3c1 3 0 6-3 7.500z"/>',
 miner:'<path d="M5 21L15 8"/><path d="M3 10c3-6 12-7 18-2-6-1-10 0-13 4"/>',
 star:'<path d="M12 3l2.700 5.600 6.100.8-4.500 4.200 1.200 6.100L12 16.800 6.500 19.700l1.200-6.100L3.200 9.400l6.100-.8z"/>',
 lock:'<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
 down:'<path d="M6 9l6 6 6-6"/>',
 target:'<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/>',
 menu:'<path d="M4 7h16M4 12h16M4 17h16"/>',
 sliders:'<path d="M4 8h9M17 8h3M4 16h3M11 16h9"/><circle cx="15" cy="8" r="2"/><circle cx="9" cy="16" r="2"/>'
};
const I=(n,w=22,st=1.8)=>`<svg style="flex:none" viewBox="0 0 24 24" width="${w}" height="${w}" fill="none" stroke="currentColor" stroke-width="${st}" stroke-linecap="round" stroke-linejoin="round">${P[n]}</svg>`;
P.alert='<path d="M12 3l10 18H2z"/><path d="M12 10v5M12 18v.5"/>';
P.hist='<path d="M4 12a8 8 0 1 0 3-6.2M4 4v4h4M12 8v4l3 2"/>';
P.coin='<circle cx="12" cy="12" r="9"/><path d="M12 7v10M9.500 9.500c0-1.500 5 -1.500 5 0s-5 1.500-5 3 5 1.500 5 0"/>';
P.play='<path d="M7 5l12 7-12 7z"/>';
P.skip='<path d="M5 5l9 7-9 7zM17 5v14"/>';
P.steward='<path d="M4 8l4 3 4-6 4 6 4-3-2 10H6z"/>';
P.hand='<path d="M8 12V5a1.500 1.500 0 0 1 3 0v6M11 11V4a1.500 1.500 0 0 1 3 0v7M14 11V6a1.500 1.500 0 0 1 3 0v8c0 4-2 6-6 6-3 0-4-2-6-5l-1-2c-.5-1 1-2 2-1l2 2"/>';
P.sel='<path d="M4 7h10M18 7h2M4 12h4M12 12h8M4 17h12M20 17h0"/><circle cx="16" cy="7" r="2"/><circle cx="10" cy="12" r="2"/><circle cx="18" cy="17" r="2"/>';
P.pickaxe='<path d="M5 21L15 8"/><path d="M3 10c3-6 12-7 18-2-6-1-10 0-13 4"/>';
P.wrench='<path d="M14 6a4 4 0 0 0 5 5l-9 9a2 2 0 0 1-3-3l9-9a4 4 0 0 0-2-2z"/>';
P.heal='<path d="M12 5v14M5 12h14"/><circle cx="12" cy="12" r="9"/>';
P.back='<path d="M15 5l-7 7 7 7"/>';
P.wheat='<path d="M12 22V9M12 9c-2-1-3-3-3-6 2 1 3 3 3 6zM12 9c2-1 3-3 3-6-2 1-3 3-3 6zM12 15c-2-.5-4-2-4-5 2 .5 4 2 4 5zM12 15c2-.5 4-2 4-5-2 .5-4 2-4 5z"/>';
P.peace='<path d="M5 12l4-4 3 3 3-3 4 4-7 7z"/>';
P.city='<path d="M4 21V9l5-3v15M9 21V11h6v10M15 21V8l5 3v10M7 12h0M12 14h0"/>';
P.pause2='<path d="M9 6v12M15 6v12"/>';
