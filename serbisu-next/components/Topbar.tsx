"use client";

import { Bell, Search, User, ChevronDown, X, Check, CheckCircle2, AlertTriangle, Info } from "lucide-react";
import { useState, useEffect, useRef } from "react";
import { collection, query, orderBy, limit, onSnapshot, where, updateDoc, doc, addDoc, serverTimestamp, getDocs, writeBatch } from "firebase/firestore";
import { db } from "@/lib/firebase";
import { useRouter } from "next/navigation";

interface Notification {
    id: string;
    title: string;
    message: string;
    type: 'info' | 'success' | 'warning' | 'error';
    read: boolean;
    createdAt: any;
}

const Topbar = () => {
    const [notifications, setNotifications] = useState<Notification[]>([]);
    const [unreadCount, setUnreadCount] = useState(0);
    const [showDropdown, setShowDropdown] = useState(false);
    const dropdownRef = useRef<HTMLDivElement>(null);
    const router = useRouter();

    useEffect(() => {
        // Real-time listener for notifications
        const q = query(
            collection(db, "admin_notifications"),
            orderBy("createdAt", "desc"),
            limit(10)
        );

        const unsubscribe = onSnapshot(q, (snapshot) => {
            const data = snapshot.docs.map(doc => ({
                id: doc.id,
                ...doc.data()
            })) as Notification[];
            setNotifications(data);
            setUnreadCount(data.filter(n => !n.read).length);
        });

        // Click outside listener
        const handleClickOutside = (event: MouseEvent) => {
            if (dropdownRef.current && !dropdownRef.current.contains(event.target as Node)) {
                setShowDropdown(false);
            }
        };
        document.addEventListener("mousedown", handleClickOutside);

        return () => {
            unsubscribe();
            document.removeEventListener("mousedown", handleClickOutside);
        };
    }, []);

    // Seeder for empty state
    useEffect(() => {
        const seedWelcome = async () => {
            const snap = await getDocs(collection(db, "admin_notifications"));
            if (snap.empty) {
                await addDoc(collection(db, "admin_notifications"), {
                    title: "Welcome to SerBisU",
                    message: "System monitoring initialized. Real-time updates active.",
                    type: "success",
                    read: false,
                    createdAt: serverTimestamp()
                });
            }
        };
        seedWelcome();
    }, []);

    const markAsRead = async (id: string) => {
        try {
            await updateDoc(doc(db, "admin_notifications", id), { read: true });
        } catch (error) {
            console.error("Error marking read:", error);
        }
    };

    const markAllRead = async () => {
        try {
            const batch = writeBatch(db);
            notifications.filter(n => !n.read).forEach(n => {
                const ref = doc(db, "admin_notifications", n.id);
                batch.update(ref, { read: true });
            });
            await batch.commit();
        } catch (error) {
            console.error("Error marking all read:", error);
        }
    };

    const getIcon = (type: string) => {
        switch (type) {
            case 'success': return <CheckCircle2 className="w-4 h-4 text-success" />;
            case 'warning': return <AlertTriangle className="w-4 h-4 text-orange-500" />;
            case 'error': return <AlertTriangle className="w-4 h-4 text-error" />;
            default: return <Info className="w-4 h-4 text-primary" />;
        }
    };

    const getTimeAgo = (timestamp: any) => {
        if (!timestamp) return 'Just now';
        const date = timestamp.toDate ? timestamp.toDate() : new Date(timestamp);
        const diff = Math.floor((new Date().getTime() - date.getTime()) / 60000);
        if (diff < 1) return 'Just now';
        if (diff < 60) return `${diff}m ago`;
        if (diff < 1440) return `${Math.floor(diff / 60)}h ago`;
        return date.toLocaleDateString();
    };

    return (
        <header className="h-16 bg-white shadow-sm flex items-center justify-between px-8 sticky top-0 z-40">
            <div className="relative w-96">
                <span className="absolute inset-y-0 left-0 pl-3 flex items-center text-text-light">
                    <Search className="w-5 h-5" />
                </span>
                <input
                    type="text"
                    className="block w-full pl-10 pr-3 py-2 border border-border rounded-lg bg-background focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary transition-all text-sm"
                    placeholder="Search..."
                />
            </div>

            <div className="flex items-center gap-6">
                <div className="relative" ref={dropdownRef}>
                    <button
                        onClick={() => setShowDropdown(!showDropdown)}
                        className="relative text-text-light hover:text-primary transition-colors p-1"
                    >
                        <Bell className="w-6 h-6" />
                        {unreadCount > 0 && (
                            <span className="absolute top-0 right-0 bg-error text-white text-[10px] font-bold w-4 h-4 flex items-center justify-center rounded-full animate-pulse">
                                {unreadCount}
                            </span>
                        )}
                    </button>

                    {showDropdown && (
                        <div className="absolute right-0 mt-3 w-80 bg-white rounded-2xl shadow-2xl border border-border/50 overflow-hidden animate-in fade-in zoom-in-95 duration-200">
                            <div className="p-4 border-b border-border/50 flex items-center justify-between bg-background/50">
                                <h3 className="text-sm font-black text-text uppercase tracking-wider">Notifications</h3>
                                {unreadCount > 0 && (
                                    <button
                                        onClick={markAllRead}
                                        className="text-[10px] font-bold text-primary hover:text-primary-light transition-colors"
                                    >
                                        Mark all read
                                    </button>
                                )}
                            </div>
                            <div className="max-h-[400px] overflow-y-auto">
                                {notifications.length > 0 ? (
                                    notifications.map((n) => (
                                        <div
                                            key={n.id}
                                            onClick={() => markAsRead(n.id)}
                                            className={`p-4 border-b border-border/30 hover:bg-background/50 transition-colors cursor-pointer group ${!n.read ? 'bg-primary/5' : ''}`}
                                        >
                                            <div className="flex gap-3">
                                                <div className={`mt-0.5 w-8 h-8 rounded-full flex items-center justify-center shrink-0 ${!n.read ? 'bg-white shadow-sm' : 'bg-background'}`}>
                                                    {getIcon(n.type)}
                                                </div>
                                                <div className="flex-1">
                                                    <div className="flex items-center justify-between mb-1">
                                                        <p className={`text-xs font-bold ${!n.read ? 'text-text' : 'text-text-light'}`}>{n.title}</p>
                                                        <span className="text-[9px] font-bold text-text-light/60">{getTimeAgo(n.createdAt)}</span>
                                                    </div>
                                                    <p className="text-[11px] text-text-light leading-relaxed line-clamp-2">{n.message}</p>
                                                </div>
                                                {!n.read && (
                                                    <div className="w-1.5 h-1.5 rounded-full bg-primary mt-2 shrink-0"></div>
                                                )}
                                            </div>
                                        </div>
                                    ))
                                ) : (
                                    <div className="p-8 text-center text-text-light/50 italic text-xs">
                                        No notifications
                                    </div>
                                )}
                            </div>
                            <div className="p-2 bg-background/50 border-t border-border/50 text-center">
                                <button className="text-[10px] font-bold text-text-light hover:text-primary transition-colors uppercase tracking-widest">
                                    View All History
                                </button>
                            </div>
                        </div>
                    )}
                </div>

                <div className="flex items-center gap-3 cursor-pointer group">
                    <div className="w-10 h-10 bg-primary/10 rounded-full flex items-center justify-center text-primary group-hover:bg-primary/20 transition-colors">
                        <User className="w-6 h-6" />
                    </div>
                    <div className="flex items-center gap-1">
                        <span className="text-sm font-semibold text-text">Admin</span>
                        <ChevronDown className="w-4 h-4 text-text-light" />
                    </div>
                </div>
            </div>
        </header>
    );
};

export default Topbar;
