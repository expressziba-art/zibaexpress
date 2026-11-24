export const bannerStyles = {
 purple: {label:'Ziba purple', colors:['#48209b','#6528d7','#8750ce']},
 sunset: {label:'Sunset', colors:['#7c2349','#b83e35','#b95617']},
 ocean: {label:'Ocean blue', colors:['#102e65','#19519e','#087580']},
 emerald: {label:'Emerald', colors:['#103f38','#176953','#397326']},
 midnight: {label:'Midnight', colors:['#101b35','#303b68','#5d397e']},
 rose: {label:'Rose', colors:['#681d4a','#993466','#a63f5a']},
} as const;
export function bannerBackground(preset: unknown): string {
 const style=bannerStyles[preset as keyof typeof bannerStyles]??bannerStyles.purple;
 return `linear-gradient(90deg,${style.colors.join(',')})`;
}
