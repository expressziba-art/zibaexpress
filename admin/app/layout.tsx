import type { Metadata } from 'next';
import './styles.css';
import {AdminLanguageProvider} from './admin-language';
export const metadata: Metadata = {title:'ZibaExpress · Studio',description:'ZibaExpress commerce administration'};
export default function Layout({children}:{children:React.ReactNode}){return <html lang="en"><body><AdminLanguageProvider>{children}</AdminLanguageProvider></body></html>}
