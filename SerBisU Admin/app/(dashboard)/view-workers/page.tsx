"use client";


import { useEffect, useState } from "react";
import { db } from "@/lib/firebase";
import { collection, getDocs } from "firebase/firestore";
import {
    Search,
    Toolbox,
    Loader2,
    MapPin,
    RefreshCw,
    User,
    Mail,
    Phone,
    Calendar,
    Briefcase,
    Activity,
    UserCheck,
    AlertCircle
} from "lucide-react";
import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

function cn(...inputs: ClassValue[]) {
    return twMerge(clsx(inputs));
}

interface SkilledWorker {
    id: string;
    fullName: string;
    email: string;
    phoneNumber: string;
    age: string | number;
    address: string;
    serviceType: string;
    experience: string;
    activityStatus: "active" | "inactive" | "offline";
    gender?: string;
    profileImage?: string;
    servicePricing?: Record<string, {
        baseRate?: number | string;
        rateType?: string;
    }>;
    priceRate?: {
        baseRate?: number | string;
        rateType?: string;
    };
}

export default function ViewWorkersPage() {
    const [workers, setWorkers] = useState<SkilledWorker[]>([]);
    const [filteredWorkers, setFilteredWorkers] = useState<SkilledWorker[]>([]);
    const [loading, setLoading] = useState(true);
    const [searchTerm, setSearchTerm] = useState("");

    const fetchWorkerData = async () => {
        setLoading(true);
        try {
            const workersSnap = await getDocs(collection(db, "skilled_workers"));
            const workersData = workersSnap.docs
                .map(doc => {
                    const data = doc.data();

                    // Determine activity status (Inactive if not seen for 7+ days)
                    let activityStatus: "active" | "inactive" | "offline" = 'inactive';
                    const now = new Date();
                    const lastSeen = data.lastSeen ? data.lastSeen.toDate() : null;

                    if (lastSeen) {
                        const daysSinceLastSeen = Math.floor((now.getTime() - lastSeen.getTime()) / (1000 * 60 * 60 * 24));
                        if (daysSinceLastSeen >= 7) {
                            activityStatus = 'inactive';
                        } else {
                            activityStatus = 'active';
                        }
                    } else {
                        activityStatus = data.isOnline ? 'active' : 'inactive';
                    }

                    return {
                        id: doc.id,
                        fullName: data.personalInfo?.fullName || data.fullName || 'Unknown',
                        email: data.personalInfo?.email || data.email || 'N/A',
                        phoneNumber: data.personalInfo?.mobileNumber || data.personalInfo?.phoneNumber || data.phone || data.phoneNumber || 'N/A',
                        age: data.personalInfo?.age || data.age || 'N/A',
                        gender: data.personalInfo?.gender || data.gender || 'N/A',
                        address: data.personalInfo?.address || data.location?.address || data.address || 'Unknown',
                        serviceType: data.serviceInfo?.serviceType || data.serviceType || 'General',
                        experience: data.serviceInfo?.experience || data.experience || 'N/A',
                        activityStatus,
                        profileImage: data.profileImage,
                        isVerified: data.status === 'verified' || data.isVerified === true,
                        servicePricing: data.servicePricing || {},
                        priceRate: data.priceRate || {}
                    } as any;
                })
                .filter(w => w.isVerified);

            setWorkers(workersData as SkilledWorker[]);
            setFilteredWorkers(workersData);
        } catch (error) {
            console.error("Error fetching workers:", error);
        } finally {
            setLoading(false);
        }
    };

    useEffect(() => {
        fetchWorkerData();
    }, []);

    useEffect(() => {
        const term = searchTerm.toLowerCase();
        const result = workers.filter(w =>
            w.fullName.toLowerCase().includes(term) ||
            w.serviceType.toLowerCase().includes(term) ||
            w.email.toLowerCase().includes(term)
        );
        setFilteredWorkers(result);
    }, [searchTerm, workers]);

    return (
        <>
            <div className="space-y-8 animate-in fade-in duration-700">
                {/* Header */}
                <div className="flex flex-col md:flex-row md:items-center justify-between gap-6 bg-white p-8 rounded-[2rem] shadow-sm border border-border/50">
                    <div className="space-y-2">
                        <div className="flex items-center gap-3">
                            <div className="p-3 bg-primary/10 rounded-2xl">
                                <Toolbox className="w-6 h-6 text-primary" />
                            </div>
                            <h1 className="text-3xl font-black tracking-tight text-text">Skilled Worker Directory</h1>
                        </div>
                        <p className="text-text-light font-medium ml-1">Monitor and view all registered skilled workers</p>
                    </div>

                    <div className="flex flex-wrap items-center gap-4">
                        <div className="relative group">
                            <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-4 h-4 text-text-light group-focus-within:text-primary transition-colors" />
                            <input
                                type="text"
                                placeholder="Search Name, Email or Service..."
                                value={searchTerm}
                                onChange={(e) => setSearchTerm(e.target.value)}
                                className="pl-12 pr-6 py-4 bg-background border-2 border-transparent rounded-2xl w-full md:w-[350px] focus:outline-none focus:border-primary/20 focus:bg-white transition-all font-bold text-sm shadow-inner"
                            />
                        </div>
                        <button
                            onClick={fetchWorkerData}
                            className="p-4 bg-background hover:bg-white border-2 border-transparent hover:border-primary/20 rounded-2xl transition-all shadow-sm active:scale-95"
                        >
                            <RefreshCw className={cn("w-5 h-5 text-text-light", loading && "animate-spin text-primary")} />
                        </button>
                    </div>
                </div>

                {/* Stats Summary */}
                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
                    <div className="bg-white p-6 rounded-[2rem] shadow-sm border border-border/50 flex items-center gap-5">
                        <div className="w-14 h-14 bg-primary/10 rounded-2xl flex items-center justify-center text-primary shadow-inner">
                            <UserCheck className="w-7 h-7" />
                        </div>
                        <div>
                            <p className="text-[10px] font-black uppercase text-text-light/50 tracking-widest">Total Registered</p>
                            <h3 className="text-2xl font-black text-text">{workers.length}</h3>
                        </div>
                    </div>
                    <div className="bg-white p-6 rounded-[2rem] shadow-sm border border-border/50 flex items-center gap-5">
                        <div className="w-14 h-14 bg-success/10 rounded-2xl flex items-center justify-center text-success shadow-inner">
                            <Activity className="w-7 h-7" />
                        </div>
                        <div>
                            <p className="text-[10px] font-black uppercase text-text-light/50 tracking-widest">Active (Past 7 Days)</p>
                            <h3 className="text-2xl font-black text-text">{workers.filter(w => w.activityStatus === 'active').length}</h3>
                        </div>
                    </div>
                    <div className="bg-white p-6 rounded-[2rem] shadow-sm border border-border/50 flex items-center gap-5">
                        <div className="w-14 h-14 bg-error/10 rounded-2xl flex items-center justify-center text-error shadow-inner">
                            <AlertCircle className="w-7 h-7" />
                        </div>
                        <div>
                            <p className="text-[10px] font-black uppercase text-text-light/50 tracking-widest">Inactive Nodes</p>
                            <h3 className="text-2xl font-black text-text">{workers.filter(w => w.activityStatus === 'inactive').length}</h3>
                        </div>
                    </div>
                </div>

                {/* Main Table */}
                <div className="bg-white rounded-[2rem] shadow-xl shadow-primary/5 border border-border/50 overflow-hidden">
                    <div className="overflow-x-auto">
                        <table className="w-full text-left border-collapse">
                            <thead>
                                <tr className="bg-background/50 border-b border-border/50">
                                    <th className="px-8 py-6 text-[10px] font-black uppercase tracking-[0.2em] text-text-light">Name & Email</th>
                                    <th className="px-8 py-6 text-[10px] font-black uppercase tracking-[0.2em] text-text-light">Contact & Age</th>
                                    <th className="px-8 py-6 text-[10px] font-black uppercase tracking-[0.2em] text-text-light">Service Offer</th>
                                    <th className="px-8 py-6 text-[10px] font-black uppercase tracking-[0.2em] text-text-light whitespace-nowrap">Experience Level</th>
                                    <th className="px-8 py-6 text-[10px] font-black uppercase tracking-[0.2em] text-text-light">Address</th>
                                    <th className="px-8 py-6 text-[10px] font-black uppercase tracking-[0.2em] text-text-light">Status</th>
                                </tr>
                            </thead>
                            <tbody className="divide-y divide-border/30">
                                {loading ? (
                                    <tr>
                                        <td colSpan={5} className="px-8 py-20 text-center">
                                            <div className="flex flex-col items-center gap-4">
                                                <Loader2 className="w-12 h-12 text-primary animate-spin" />
                                                <p className="text-text-light font-black uppercase tracking-widest text-[10px]">Assembling Worker Data...</p>
                                            </div>
                                        </td>
                                    </tr>
                                ) : filteredWorkers.length === 0 ? (
                                    <tr>
                                        <td colSpan={5} className="px-8 py-20 text-center text-text-light/50 font-black uppercase tracking-widest">No workers found matching your search.</td>
                                    </tr>
                                ) : (
                                    filteredWorkers.map((worker) => (
                                        <tr key={worker.id} className="hover:bg-primary/[0.02] transition-colors group">
                                            <td className="px-8 py-6">
                                                <div className="flex items-center gap-4">
                                                    <div className="w-12 h-12 rounded-2xl bg-primary/10 border-2 border-white shadow-md overflow-hidden flex items-center justify-center shrink-0">
                                                        {worker.profileImage ? (
                                                            <img src={worker.profileImage} alt="" className="w-full h-full object-cover" />
                                                        ) : (
                                                            <User className="w-6 h-6 text-primary" />
                                                        )}
                                                    </div>
                                                    <div className="min-w-0">
                                                        <p className="text-sm font-black text-text truncate group-hover:text-primary transition-colors">{worker.fullName}</p>
                                                        <div className="flex items-center gap-2 mt-0.5">
                                                            <Mail className="w-3 h-3 text-text-light/40" />
                                                            <p className="text-[10px] font-bold text-text-light/70 truncate">{worker.email}</p>
                                                        </div>
                                                    </div>
                                                </div>
                                            </td>
                                            <td className="px-8 py-6">
                                                <div className="space-y-1.5">
                                                    <div className="flex items-center gap-2">
                                                        <div className="p-1 bg-success/10 rounded-lg">
                                                            <Phone className="w-3 h-3 text-success" />
                                                        </div>
                                                        <span className="text-xs font-bold text-text">{worker.phoneNumber}</span>
                                                    </div>
                                                    <div className="flex items-center gap-2">
                                                        <div className="p-1 bg-blue-500/10 rounded-lg">
                                                            <Calendar className="w-3 h-3 text-blue-500" />
                                                        </div>
                                                        <span className="text-[10px] font-bold text-text-light">{worker.age} Years Old • {worker.gender}</span>
                                                    </div>
                                                </div>
                                            </td>
                                            <td className="px-8 py-6 text-sm font-black text-text">
                                                <div className="flex items-center gap-2">
                                                    <div className="p-1.5 bg-primary/10 rounded-xl">
                                                        <Toolbox className="w-3.5 h-3.5 text-primary" />
                                                    </div>
                                                    {worker.serviceType}
                                                </div>
                                                {worker.servicePricing && Object.keys(worker.servicePricing).length > 0 ? (
                                                    <div className="mt-2 space-y-1">
                                                        {Object.entries(worker.servicePricing).slice(0, 1).map(([service, price]) => (
                                                            <div key={service} className="text-[10px] font-bold text-primary flex items-center gap-1">
                                                                <span>₱{price.baseRate} {price.rateType === 'Per Hour' ? '/hr' : price.rateType === 'Per Day' ? '/day' : '/job'}</span>
                                                            </div>
                                                        ))}
                                                        {Object.keys(worker.servicePricing).length > 1 && (
                                                            <span className="text-[9px] text-text-light italic">+{Object.keys(worker.servicePricing).length - 1} more rates</span>
                                                        )}
                                                    </div>
                                                ) : worker.priceRate?.baseRate ? (
                                                    <div className="mt-2 text-[10px] font-bold text-primary">
                                                        ₱{worker.priceRate.baseRate} {worker.priceRate.rateType === 'Per Hour' ? '/hr' : worker.priceRate.rateType === 'Per Day' ? '/day' : '/job'}
                                                    </div>
                                                ) : null}
                                            </td>
                                            <td className="px-8 py-6">
                                                <div className="flex items-center gap-2 text-xs font-bold text-text-light">
                                                    <Briefcase className="w-3.5 h-3.5 text-accent" />
                                                    {worker.experience} Level
                                                </div>
                                            </td>
                                            <td className="px-8 py-6">
                                                <div className="flex items-start gap-2 max-w-[180px]">
                                                    <MapPin className="w-3 h-3 text-error shrink-0 mt-0.5" />
                                                    <p className="text-[10px] font-medium text-text-light line-clamp-2 leading-tight">{worker.address}</p>
                                                </div>
                                            </td>
                                            <td className="px-8 py-6">
                                                <div className={cn(
                                                    "inline-flex items-center gap-2 px-4 py-2 rounded-full text-[10px] font-black uppercase tracking-widest border-2",
                                                    worker.activityStatus === 'active'
                                                        ? "bg-success/10 text-success border-success/30 shadow-lg shadow-success/10"
                                                        : "bg-error/10 text-error border-error/30 opacity-60"
                                                )}>
                                                    <div className={cn("w-2 h-2 rounded-full", worker.activityStatus === 'active' ? "bg-success" : "bg-error")} />
                                                    {worker.activityStatus === 'active' ? "Active" : "Inactive"}
                                                </div>
                                            </td>
                                        </tr>
                                    ))
                                )}
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>
        </>
    );
}
