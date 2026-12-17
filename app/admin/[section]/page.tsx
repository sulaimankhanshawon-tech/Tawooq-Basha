import {redirect} from "next/navigation";
import AdminPage from "../page";
const allowed=["orders","menu","offers","access","loyalty","branding","reports"];
export default async function AdminSectionPage({params}:{params:Promise<{section:string}>}){
 const {section}=await params;
 if(!allowed.includes(section))redirect("/admin/orders");
 return <AdminPage/>;
}
