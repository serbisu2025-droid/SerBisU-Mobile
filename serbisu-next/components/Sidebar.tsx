"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import {
    Home,
    Users,
    Toolbox,
    ClipboardList,
    ChartLine,
    MessageSquare,
    Headset,
    Settings,
    LogOut
} from "lucide-react";
import { auth } from "@/lib/firebase";
import { useRouter } from "next/navigation";

const Sidebar = () => {
    const pathname = usePathname();
    const router = useRouter();

    const menuItems = [
        { title: "Dashboard", icon: <Home className="w-5 h-5" />, path: "/dashboard" },
        { title: "Homeowners", icon: <Users className="w-5 h-5" />, path: "/users" },
        { title: "Skilled Workers", icon: <Toolbox className="w-5 h-5" />, path: "/skilled-workers" },
        { title: "Logs", icon: <ClipboardList className="w-5 h-5" />, path: "/logs" },
        { title: "Analytics", icon: <ChartLine className="w-5 h-5" />, path: "/analytics" },
        { title: "SMS Announcements", icon: <MessageSquare className="w-5 h-5" />, path: "/sms" },
        { title: "Support Requests", icon: <Headset className="w-5 h-5" />, path: "/support" },
        { title: "Settings", icon: <Settings className="w-5 h-5" />, path: "/settings" },
    ];

    const handleLogout = async () => {
        try {
            await auth.signOut();
            router.push("/");
        } catch (error) {
            console.error("Logout error:", error);
        }
    };

    return (
        <aside className="fixed left-0 top-0 w-64 h-screen bg-primary text-white flex flex-col z-50">
            <div className="p-6">
                <h2 className="text-2xl font-bold">SerBisU</h2>
                <p className="text-primary-light text-sm">Admin Portal</p>
            </div>

            <nav className="flex-1 px-4 py-4">
                <ul className="space-y-2">
                    {menuItems.map((item) => (
                        <li key={item.path}>
                            <Link
                                href={item.path}
                                className={`flex items-center gap-3 px-4 py-3 rounded-lg transition-colors ${pathname === item.path
                                        ? "bg-primary-light text-white"
                                        : "text-white/80 hover:bg-white/10 hover:text-white"
                                    }`}
                            >
                                {item.icon}
                                <span className="font-medium">{item.title}</span>
                            </Link>
                        </li>
                    ))}
                </ul>
            </nav>

            <div className="p-4 border-t border-white/10">
                <button
                    onClick={handleLogout}
                    className="flex items-center gap-3 w-full px-4 py-3 text-white/80 hover:text-white transition-colors"
                >
                    <LogOut className="w-5 h-5" />
                    <span className="font-medium">Logout</span>
                </button>
                <p className="text-center text-xs text-white/40 mt-4">© 2024 SerBisU</p>
            </div>
        </aside>
    );
};

export default Sidebar;
