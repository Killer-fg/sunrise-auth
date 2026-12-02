export function EsportIcon({name,className=''}:{name:string;className?:string}){
 const paths:Record<string,React.ReactNode>={
  team:<><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2m20 0v-2a4 4 0 0 0-3-3.87"/><circle cx="9" cy="7" r="4"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></>,
  speed:<><path d="M3.5 18a9 9 0 1 1 17 0M12 4v2M5.3 7.3l1.4 1.4M4 14h2m12 0h2m-2.7-6.7-4.9 7.1"/><circle cx="12" cy="15" r="1.5"/></>,
  bolt:<path d="m13 2-9 12h7l-1 8 10-13h-7l1-7Z"/>,
  windows:<><path d="m3 5 8-1v7H3V5Zm10-1 8-1v8h-8V4ZM3 13h8v7l-8-1v-6Zm10 0h8v8l-8-1v-7Z"/></>,
  sliders:<><path d="M3 5h4m4 0h10M3 12h10m4 0h4M3 19h4m4 0h10"/><circle cx="9" cy="5" r="2"/><circle cx="15" cy="12" r="2"/><circle cx="9" cy="19" r="2"/></>,
  trophy:<><path d="M8 3h8v6a4 4 0 0 1-8 0V3Zm4 10v6m-4 2h8M8 5H4v2a4 4 0 0 0 4 4m8-6h4v2a4 4 0 0 1-4 4"/></>,
  crown:<path d="m3 6 5 4 4-7 4 7 5-4-2 13H5L3 6Zm2 10h14"/>,
  shield:<path d="m12 3 8 3v5c0 5-8 10-8 10S4 16 4 11V6l8-3Z"/>,
  message:<path d="M4 3h16v13H9l-5 5V3Zm4 5h8m-8 4h5"/>,
  key:<><circle cx="8" cy="8" r="5"/><path d="m12 12 9 9m-3-3 3-3m-6 0 3-3"/></>,
 };
 return <svg className={className} width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{paths[name]||paths.bolt}</svg>;
}
