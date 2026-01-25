"use client";

import DashboardLayout from "@/components/DashboardLayout";
import { useEffect, useState } from "react";
import { db } from "@/lib/firebase";
import { collection, getDocs, deleteDoc, doc, updateDoc, serverTimestamp, query, where, orderBy } from "firebase/firestore";
import {
    Search,
    Trash2,
    Mail,
    Phone,
    Filter,
    Toolbox,
    Star,
    CheckCircle2,
    XCircle,
    Loader2,
    MapPin,
    RefreshCw,
    Download,
    Eye,
    ChevronDown,
    Clock,
    User,
    Check,
    X,
    FileText,
    ShieldCheck,
    Briefcase,
    Calendar,
    ArrowUp,
    ArrowDown,
    Undo2
} from "lucide-react";
import Image from "next/image";
import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

function cn(...inputs: ClassValue[]) {
    return twMerge(clsx(inputs));
}

interface Service {
    id: string;
    name: string;
    category: string;
}

interface VerificationData {
    detectedIdType?: string;
    extractedName?: string;
    extractedLicenseNumber?: string;
    extractedDOB?: string;
    extractedAddress?: string;
    rawOcrText?: string;
}

interface SkilledWorker {
    id: string;
    fullName?: string;
    age?: number | string;
    email?: string;
    phoneNumber?: string;
    personalInfo?: {
        fullName?: string;
        email?: string;
        phoneNumber?: string;
        mobileNumber?: string;
        age?: number | string;
        address?: string;
    };
    serviceInfo?: {
        serviceType?: string;
        providerType?: string;
        bio?: string;
        experience?: string;
        workingHours?: {
            from?: string;
            to?: string;
        };
    };
    serviceType?: string;
    services?: string[];
    providerType?: string;
    rating?: number;
    jobsCompleted?: number;
    orders?: number;
    isVerified?: boolean;
    status?: string;
    location?: any;
    lastSeen?: any;
    isOnline?: boolean;
    rejectionReason?: string;
    activeJobs?: number;
    profileImage?: string;
    serviceAreas?: string[];
    // Documents
    idFrontUrl?: string;
    idBackUrl?: string;
    faceScanUrl?: string;
    brgyClearanceUrl?: string;
    businessPermitUrl?: string;
    sectRegistrationUrl?: string;
    proofOfWorkUrls?: string[];
    verificationData?: VerificationData;
}

export default function SkilledWorkersPage() {
    const [workers, setWorkers] = useState<SkilledWorker[]>([]);
    const [filteredWorkers, setFilteredWorkers] = useState<SkilledWorker[]>([]);
    const [services, setServices] = useState<Service[]>([]);
    const [loading, setLoading] = useState(true);
    const [searchTerm, setSearchTerm] = useState("");
    const [selectedWorker, setSelectedWorker] = useState<SkilledWorker | null>(null);
    const [showModal, setShowModal] = useState(false);

    // Filters
    const [filters, setFilters] = useState({
        category: "all",
        service: "all",
        status: "all",
        availability: "all"
    });

    const fetchWorkerData = async () => {
        setLoading(true);
        try {
            // Fetch Services for filters
            const servicesSnap = await getDocs(collection(db, "services"));
            const servicesData = servicesSnap.docs.map(doc => ({ id: doc.id, ...doc.data() })) as Service[];
            setServices(servicesData);

            // Fetch Workers
            const workersSnap = await getDocs(collection(db, "skilled_workers"));
            const workersData = workersSnap.docs.map(doc => {
                const data = doc.data();

                // Determine activity status logic from original
                let activityStatus = 'inactive';
                const now = new Date();
                const lastSeen = data.lastSeen ? data.lastSeen.toDate() : null;

                if (lastSeen) {
                    const minutesSinceLastSeen = Math.floor((now.getTime() - lastSeen.getTime()) / (1000 * 60));
                    const daysSinceLastSeen = Math.floor((now.getTime() - lastSeen.getTime()) / (1000 * 60 * 60 * 24));

                    if (daysSinceLastSeen >= 7) activityStatus = 'inactive';
                    else if (minutesSinceLastSeen <= 5) activityStatus = 'active';
                    else if (data.isOnline === true) activityStatus = 'active';
                    else activityStatus = 'active'; // Original logic had 'active' for < 7 days
                } else {
                    activityStatus = data.isOnline ? 'active' : 'offline';
                }

                return {
                    id: doc.id,
                    ...data,
                    activityStatus,
                    fullName: data.personalInfo?.fullName || data.fullName || 'Unknown',
                    phoneNumber: data.personalInfo?.mobileNumber || data.personalInfo?.phoneNumber || data.phone || data.phoneNumber || 'N/A',
                    serviceType: data.serviceInfo?.serviceType || data.serviceType || 'General',
                    providerType: data.serviceInfo?.providerType || data.providerType || 'Freelancer',
                    isVerified: data.status === 'verified',
                    jobsCompleted: data.orders || 0,
                    location: data.location?.address || data.personalInfo?.address || 'Unknown',
                } as SkilledWorker;
            });
            setWorkers(workersData);
            setFilteredWorkers(workersData);
        } catch (error) {
            console.error("Error fetching data:", error);
        } finally {
            setLoading(false);
        }
    };

    useEffect(() => {
        fetchWorkerData();
    }, []);

    useEffect(() => {
        const applyFilters = () => {
            let result = workers;

            // Search Filter
            if (searchTerm) {
                const term = searchTerm.toLowerCase();
                result = result.filter(w =>
                    w.fullName?.toLowerCase().includes(term) ||
                    w.serviceType?.toLowerCase().includes(term) ||
                    w.id.toLowerCase().includes(term)
                );
            }

            // Dropdown Filters
            if (filters.category !== "all") {
                result = result.filter(w => {
                    const workerServices = w.services || [w.serviceType || ""];
                    return workerServices.some(s => {
                        const serviceObj = services.find(serv => serv.name === s);
                        return serviceObj && serviceObj.category === filters.category;
                    });
                });
            }

            if (filters.service !== "all") {
                result = result.filter(w =>
                    (w.services && w.services.includes(filters.service)) ||
                    w.serviceType === filters.service
                );
            }

            if (filters.status !== "all") {
                if (filters.status === "verified") result = result.filter(w => w.isVerified);
                else result = result.filter(w => !w.isVerified);
            }

            if (filters.availability !== "all") {
                result = result.filter(w => (w as any).activityStatus === filters.availability);
            }

            setFilteredWorkers(result);
        };

        applyFilters();
    }, [searchTerm, filters, workers, services]);

    const sendSms = async (phone: string, message: string) => {
        try {
            if (!phone || phone === 'N/A') return;

            const response = await fetch('/api/sms', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                    message: message,
                    numbers: phone // local API expects 'numbers'
                })
            });

            if (!response.ok) {
                console.error('Failed to send SMS, status:', response.status);
            }
        } catch (e) {
            console.error('Failed to send SMS:', e);
        }
    };

    const handleUpdateStatus = async (worker: SkilledWorker, newStatus: string) => {
        let reason = "";
        if (newStatus === "rejected") {
            reason = prompt("Please provide a reason for rejection:") || "";
            if (!reason) return;
        }

        try {
            const update: any = {
                status: newStatus,
                updatedAt: serverTimestamp()
            };

            if (newStatus === 'verified') {
                update.isVerified = true;
                update.rejectionReason = null;
                update.verifiedAt = serverTimestamp();
                update.verifiedBy = 'admin';
            } else {
                update.isVerified = false;
                update.rejectionReason = reason;
                update.rejectedAt = serverTimestamp();
                update.rejectedBy = 'admin';
            }

            await updateDoc(doc(db, "skilled_workers", worker.id), update);

            // Send SMS
            const msg = newStatus === 'verified'
                ? `Hi ${worker.fullName}, your SerBisU provider account has been verified. You can now receive jobs.`
                : `Hi ${worker.fullName}, your SerBisU provider application was rejected: ${reason}. You may update your details and reapply.`;

            await sendSms(worker.phoneNumber || "", msg);

            // Update local state
            setWorkers(prev => prev.map(w => w.id === worker.id ? { ...w, ...update, isVerified: newStatus === 'verified' } : w));
            alert(`Worker ${newStatus} successfully.`);
        } catch (error) {
            console.error("Error updating status:", error);
            alert("Failed to update status.");
        }
    };

    const handleDelete = async (id: string) => {
        if (confirm("Are you sure you want to delete this skilled worker?")) {
            try {
                await deleteDoc(doc(db, "skilled_workers", id));
                setWorkers(prev => prev.filter(w => w.id !== id));
            } catch (error) {
                console.error("Error deleting worker:", error);
            }
        }
    };

    const exportToCSV = () => {
        const headers = ["Full Name", "Phone", "Type", "Service", "Location", "Rating", "Jobs", "Verified", "Status"];
        const rows = workers.map(w => [
            w.fullName,
            w.phoneNumber,
            w.providerType,
            w.serviceType,
            w.location,
            w.rating?.toFixed(1) || "0.0",
            w.jobsCompleted || 0,
            w.isVerified ? "Yes" : "No",
            w.status
        ]);

        const csvContent = [headers, ...rows].map(e => e.join(",")).join("\n");
        const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
        const url = URL.createObjectURL(blob);
        const link = document.createElement('a');
        link.href = url;
        link.download = `skilled_workers_${new Date().toISOString().slice(0, 10)}.csv`;
        link.click();
    };

    const formatLastSeen = (date: any) => {
        if (!date) return 'Unknown';
        const d = date.toDate ? date.toDate() : new Date(date);
        const diff = (new Date().getTime() - d.getTime()) / 1000;
        if (diff < 60) return 'Just now';
        if (diff < 3600) return `${Math.floor(diff / 60)} mins ago`;
        if (diff < 86400) return `${Math.floor(diff / 3600)} hours ago`;
        return d.toLocaleDateString();
    };

    const categories = Array.from(new Set(services.map(s => s.category)));

    return (
        <DashboardLayout>
            {/* Header */}
            <div className="flex flex-col md:flex-row md:items-center justify-between gap-4 mb-8">
                <div>
                    <h1 className="text-3xl font-bold text-text">Service Providers</h1>
                    <div className="h-1.5 w-16 bg-gradient-to-r from-primary to-accent rounded-full mt-2"></div>
                </div>
                <div className="flex items-center gap-3">
                    <button
                        onClick={fetchWorkerData}
                        className="flex items-center gap-2 px-5 py-2.5 bg-white border border-border rounded-xl text-sm font-semibold hover:bg-background transition-all shadow-sm active:scale-95"
                    >
                        <RefreshCw className={cn("w-4 h-4", loading && "animate-spin")} />
                        Refresh
                    </button>
                    <button
                        onClick={exportToCSV}
                        className="flex items-center gap-2 px-5 py-2.5 bg-success text-white rounded-xl text-sm font-bold hover:bg-success/90 transition-all shadow-sm active:scale-95"
                    >
                        <Download className="w-4 h-4" />
                        Export
                    </button>
                </div>
            </div>

            {/* Stats */}
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
                <StatCard
                    title="Total Providers"
                    value={workers.length}
                    icon={<Toolbox className="w-6 h-6" />}
                    color="blue"
                    change="+8%"
                />
                <StatCard
                    title="Verified Providers"
                    value={workers.filter(w => w.isVerified).length}
                    icon={<CheckCircle2 className="w-6 h-6" />}
                    color="teal"
                    change="+12%"
                />
                <StatCard
                    title="Avg. Rating"
                    value={(workers.reduce((s, w) => s + (w.rating || 0), 0) / (workers.length || 1)).toFixed(1)}
                    icon={<Star className="w-6 h-6" />}
                    color="purple"
                    change="+0.2"
                />
                <StatCard
                    title="Active Jobs"
                    value={workers.reduce((s, w) => s + (w.activeJobs || 0), 0)}
                    icon={<Briefcase className="w-6 h-6" />}
                    color="orange"
                    change="-3%"
                    negative
                />
            </div>

            {/* Filters */}
            <div className="bg-white p-6 rounded-2xl shadow-sm border border-border/50 mb-8">
                <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-6 items-end">
                    <div className="lg:col-span-1">
                        <label className="text-xs font-extrabold text-text-light uppercase tracking-wider mb-2 block flex items-center gap-2">
                            <Search className="w-3 h-3 text-primary" /> Search
                        </label>
                        <div className="relative">
                            <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-light" />
                            <input
                                type="text"
                                placeholder="Name or ID..."
                                value={searchTerm}
                                onChange={(e) => setSearchTerm(e.target.value)}
                                className="w-full pl-10 pr-4 py-3 bg-background/50 border border-border rounded-xl text-sm focus:outline-none focus:ring-2 focus:ring-primary/20 transition-all font-medium"
                            />
                        </div>
                    </div>

                    <div>
                        <FilterLabel icon={<Filter className="w-3 h-3 text-primary" />} label="Category" />
                        <select
                            value={filters.category}
                            onChange={(e) => setFilters(f => ({ ...f, category: e.target.value }))}
                            className="w-full px-4 py-3 bg-background/50 border border-border rounded-xl text-sm focus:outline-none transition-all font-semibold appearance-none cursor-pointer"
                        >
                            <option value="all">All Categories</option>
                            {categories.map(c => <option key={c} value={c}>{c}</option>)}
                        </select>
                    </div>

                    <div>
                        <FilterLabel icon={<Toolbox className="w-3 h-3 text-primary" />} label="Service" />
                        <select
                            value={filters.service}
                            onChange={(e) => setFilters(f => ({ ...f, service: e.target.value }))}
                            className="w-full px-4 py-3 bg-background/50 border border-border rounded-xl text-sm focus:outline-none transition-all font-semibold appearance-none cursor-pointer"
                        >
                            <option value="all">All Services</option>
                            {services.map(s => <option key={s.id} value={s.name}>{s.name}</option>)}
                        </select>
                    </div>

                    <div>
                        <FilterLabel icon={<ShieldCheck className="w-3 h-3 text-primary" />} label="Verification" />
                        <select
                            value={filters.status}
                            onChange={(e) => setFilters(f => ({ ...f, status: e.target.value }))}
                            className="w-full px-4 py-3 bg-background/50 border border-border rounded-xl text-sm focus:outline-none transition-all font-semibold appearance-none cursor-pointer"
                        >
                            <option value="all">All Statuses</option>
                            <option value="verified">Verified</option>
                            <option value="pending">Pending</option>
                        </select>
                    </div>

                    <button
                        onClick={() => {
                            setFilters({ category: "all", service: "all", status: "all", availability: "all" });
                            setSearchTerm("");
                        }}
                        className="flex items-center justify-center gap-2 px-4 py-3 bg-background border border-border rounded-xl text-sm font-bold text-text-light hover:bg-border/30 transition-all active:scale-95"
                    >
                        <Undo2 className="w-4 h-4" />
                        Reset Filters
                    </button>
                </div>
            </div>

            {/* Table */}
            <div className="bg-white rounded-2xl shadow-xl border border-border/50 overflow-hidden">
                {loading ? (
                    <div className="p-32 flex flex-col items-center justify-center text-text-light gap-6">
                        <Loader2 className="w-12 h-12 animate-spin text-primary" />
                        <p className="font-bold text-lg animate-pulse">Loading providers...</p>
                    </div>
                ) : (
                    <div className="overflow-x-auto">
                        <table className="w-full text-left">
                            <thead className="bg-background/80 backdrop-blur-sm text-text-light text-[11px] uppercase font-black tracking-[0.1em]">
                                <tr>
                                    <th className="px-8 py-5">Provider Info</th>
                                    <th className="px-8 py-5">Service Details</th>
                                    <th className="px-8 py-5">Rating & Jobs</th>
                                    <th className="px-8 py-5">Verification</th>
                                    <th className="px-8 py-5">Activity</th>
                                    <th className="px-8 py-5 text-right">Actions</th>
                                </tr>
                            </thead>
                            <tbody className="divide-y divide-border/30">
                                {filteredWorkers.length > 0 ? (
                                    filteredWorkers.map((worker) => (
                                        <tr key={worker.id} className="hover:bg-primary/5 transition-all group">
                                            <td className="px-8 py-6">
                                                <div className="flex items-center gap-4">
                                                    <div className="relative">
                                                        <div className="w-12 h-12 rounded-2xl bg-accent/10 flex items-center justify-center text-accent overflow-hidden ring-4 ring-accent/5">
                                                            {worker.profileImage ? (
                                                                <img src={worker.profileImage} alt={worker.fullName} className="w-full h-full object-cover" />
                                                            ) : (
                                                                <User className="w-6 h-6" />
                                                            )}
                                                        </div>
                                                        <div className={cn(
                                                            "absolute -bottom-1 -right-1 w-4 h-4 rounded-full border-4 border-white",
                                                            (worker as any).activityStatus === 'active' ? "bg-success" : "bg-text-light"
                                                        )}></div>
                                                    </div>
                                                    <div>
                                                        <p className="text-sm font-bold text-text group-hover:text-primary transition-colors">
                                                            {worker.fullName}
                                                        </p>
                                                        <div className="flex items-center gap-2 mt-1">
                                                            <span className={cn(
                                                                "text-[9px] font-black uppercase px-2 py-0.5 rounded-full",
                                                                worker.providerType === 'Business' ? "bg-blue-600/10 text-blue-600" : "bg-teal-600/10 text-teal-600"
                                                            )}>
                                                                {worker.providerType}
                                                            </span>
                                                            <span className="text-[10px] text-text-light font-mono opacity-60">#{worker.id.slice(-6).toUpperCase()}</span>
                                                        </div>
                                                    </div>
                                                </div>
                                            </td>
                                            <td className="px-8 py-6">
                                                <div>
                                                    <p className="text-sm font-bold text-text mb-1">{worker.serviceType}</p>
                                                    <div className="flex items-center gap-1.5 text-[11px] text-text-light font-medium">
                                                        <MapPin className="w-3 h-3 text-red-500" />
                                                        {worker.location}
                                                    </div>
                                                </div>
                                            </td>
                                            <td className="px-8 py-6">
                                                <div className="flex items-center gap-6">
                                                    <div className="flex flex-col">
                                                        <div className="flex items-center gap-1 text-orange-500 font-black">
                                                            <Star className="w-3.5 h-3.5 fill-current" />
                                                            <span className="text-sm">{worker.rating?.toFixed(1) || "0.0"}</span>
                                                        </div>
                                                        <span className="text-[10px] text-text-light/60 font-bold uppercase mt-1">Quality</span>
                                                    </div>
                                                    <div className="h-8 w-px bg-border/50"></div>
                                                    <div className="flex flex-col">
                                                        <span className="text-sm font-black text-text">{worker.jobsCompleted}</span>
                                                        <span className="text-[10px] text-text-light/60 font-bold uppercase mt-1">Orders</span>
                                                    </div>
                                                </div>
                                            </td>
                                            <td className="px-8 py-6">
                                                <div className="flex flex-col gap-2">
                                                    <select
                                                        value={worker.status || 'pending'}
                                                        onChange={(e) => handleUpdateStatus(worker, e.target.value)}
                                                        className={cn(
                                                            "text-[10px] font-black uppercase px-3 py-1.5 rounded-full border-2 transition-all cursor-pointer focus:outline-none appearance-none text-center min-w-[100px]",
                                                            worker.isVerified
                                                                ? "bg-success/10 text-success border-success/30 hover:bg-success/20"
                                                                : "bg-orange-500/10 text-orange-500 border-orange-500/30 hover:bg-orange-500/20"
                                                        )}
                                                    >
                                                        <option value="verified">Verified</option>
                                                        <option value="pending">Pending</option>
                                                        <option value="rejected">Rejected</option>
                                                    </select>
                                                </div>
                                            </td>
                                            <td className="px-8 py-6">
                                                <div className="flex flex-col">
                                                    <span className={cn(
                                                        "text-[10px] font-bold uppercase px-2 py-0.5 rounded-full w-fit",
                                                        (worker as any).activityStatus === 'active' ? "bg-success/10 text-success" : "bg-text-light/10 text-text-light"
                                                    )}>
                                                        {(worker as any).activityStatus}
                                                    </span>
                                                    {worker.lastSeen && (
                                                        <span className="text-[10px] text-text-light/60 font-medium mt-1.5 flex items-center gap-1">
                                                            <Clock className="w-2.5 h-2.5" />
                                                            {formatLastSeen(worker.lastSeen)}
                                                        </span>
                                                    )}
                                                </div>
                                            </td>
                                            <td className="px-8 py-6 text-right">
                                                <div className="flex justify-end gap-3 opacity-0 group-hover:opacity-100 translate-x-4 group-hover:translate-x-0 transition-all duration-300">
                                                    <button
                                                        onClick={() => { setSelectedWorker(worker); setShowModal(true); }}
                                                        className="p-2.5 bg-white shadow-sm border border-border rounded-xl text-primary hover:bg-primary hover:text-white transition-all transform active:scale-90"
                                                        title="View Details"
                                                    >
                                                        <Eye className="w-4 h-4" />
                                                    </button>
                                                    <button
                                                        onClick={() => handleDelete(worker.id)}
                                                        className="p-2.5 bg-white shadow-sm border border-border rounded-xl text-error hover:bg-error hover:text-white transition-all transform active:scale-90"
                                                        title="Delete Provider"
                                                    >
                                                        <Trash2 className="w-4 h-4" />
                                                    </button>
                                                </div>
                                            </td>
                                        </tr>
                                    ))
                                ) : (
                                    <tr>
                                        <td colSpan={6} className="px-8 py-32 text-center">
                                            <div className="flex flex-col items-center gap-4 text-text-light/40">
                                                <Toolbox className="w-16 h-16" />
                                                <p className="text-xl font-black italic uppercase tracking-widest">No providers found</p>
                                            </div>
                                        </td>
                                    </tr>
                                )}
                            </tbody>
                        </table>
                    </div>
                )}
            </div>

            {/* Modal */}
            {showModal && selectedWorker && (
                <WorkerDetailsModal
                    worker={selectedWorker}
                    onClose={() => { setShowModal(false); setSelectedWorker(null); }}
                    onStatusUpdate={handleUpdateStatus}
                />
            )}
        </DashboardLayout>
    );
}

function StatCard({ title, value, icon, color, change, negative }: any) {
    const colors = {
        blue: "bg-blue-600",
        teal: "bg-teal-500",
        purple: "bg-purple-600",
        orange: "bg-orange-500"
    };

    return (
        <div className="bg-white p-6 rounded-2xl shadow-sm border border-border/50 transition-all hover:-translate-y-1 hover:shadow-xl relative overflow-hidden group">
            <div className={`absolute top-0 left-0 w-full h-1 ${colors[color as keyof typeof colors]} opacity-0 group-hover:opacity-100 transition-opacity`}></div>
            <div className="flex items-center gap-5">
                <div className={cn("w-14 h-14 rounded-2xl flex items-center justify-center text-white shadow-lg", colors[color as keyof typeof colors])}>
                    {icon}
                </div>
                <div className="flex-1">
                    <h3 className="text-xs font-black text-text-light/60 uppercase tracking-widest mb-1">{title}</h3>
                    <p className="text-2xl font-black text-text leading-none">{value}</p>
                    <div className={cn(
                        "flex items-center gap-1.5 mt-2 text-[11px] font-bold px-2 py-0.5 rounded-full w-fit",
                        negative ? "bg-error/10 text-error" : "bg-success/10 text-success"
                    )}>
                        {negative ? <ArrowDown className="w-3 h-3" /> : <ArrowUp className="w-3 h-3" />}
                        {change}
                    </div>
                </div>
            </div>
        </div>
    );
}

function FilterLabel({ icon, label }: any) {
    return (
        <label className="text-xs font-extrabold text-text-light uppercase tracking-wider mb-2 block flex items-center gap-2 ml-1">
            {icon} {label}
        </label>
    );
}

function WorkerDetailsModal({ worker, onClose, onStatusUpdate }: { worker: SkilledWorker, onClose: () => void, onStatusUpdate: any }) {
    const [activeTab, setActiveTab] = useState('overview');
    const isFreelancer = worker.providerType === 'Freelancer';

    return (
        <div className="fixed inset-0 z-[100] flex items-center justify-center p-4 md:p-8">
            <div className="absolute inset-0 bg-text/60 backdrop-blur-md" onClick={onClose}></div>
            <div className="bg-white w-full max-w-4xl max-h-full overflow-y-auto rounded-3xl shadow-2xl relative z-10 animate-in zoom-in-95 duration-200">
                {/* Modal Header */}
                <div className="sticky top-0 bg-white/80 backdrop-blur-xl border-bottom border-border/50 p-6 flex items-center justify-between z-20">
                    <div className="flex items-center gap-4">
                        <div className="w-12 h-12 rounded-2xl bg-primary/10 flex items-center justify-center text-primary">
                            <User className="w-6 h-6" />
                        </div>
                        <div>
                            <h2 className="text-xl font-bold text-text group-hover:text-primary transition-colors">
                                {worker.fullName}
                            </h2>
                            <p className="text-xs text-text-light font-bold uppercase tracking-wider opacity-60">Provider Details</p>
                        </div>
                    </div>
                    <button onClick={onClose} className="p-2 hover:bg-background rounded-xl transition-all active:scale-90">
                        <X className="w-6 h-6" />
                    </button>
                </div>

                <div className="p-8">
                    {/* Top Section */}
                    <div className="grid grid-cols-1 md:grid-cols-3 gap-8 mb-12">
                        <div className="md:col-span-1">
                            <div className="aspect-square rounded-3xl overflow-hidden ring-8 ring-background mb-4 shadow-inner">
                                {worker.profileImage ? (
                                    <img src={worker.profileImage} alt={worker.fullName} className="w-full h-full object-cover" />
                                ) : (
                                    <div className="w-full h-full bg-accent text-white flex items-center justify-center text-6xl font-black">
                                        {worker.fullName?.charAt(0)}
                                    </div>
                                )}
                            </div>
                            <div className="flex flex-wrap gap-2 justify-center">
                                <span className="bg-primary/10 text-primary text-[10px] font-black uppercase px-3 py-1 rounded-full">{worker.serviceType}</span>
                                <span className={cn(
                                    "text-[10px] font-black uppercase px-3 py-1 rounded-full",
                                    worker.isVerified ? "bg-success/10 text-success" : "bg-orange-500/10 text-orange-500"
                                )}>
                                    {worker.status}
                                </span>
                            </div>
                        </div>

                        <div className="md:col-span-2 space-y-6">
                            <div className="grid grid-cols-2 gap-6 bg-background/50 p-6 rounded-3xl border border-border/50">
                                <DetailItem icon={<Mail className="w-4 h-4" />} label="Email Address" value={worker.personalInfo?.email || "Not provided"} />
                                <DetailItem icon={<Phone className="w-4 h-4" />} label="Phone Number" value={worker.phoneNumber} />
                                <DetailItem icon={<Calendar className="w-4 h-4" />} label="Age" value={worker.age || "N/A"} />
                                <DetailItem icon={<MapPin className="w-4 h-4" />} label="Main Location" value={worker.location} />
                            </div>

                            <div className="flex items-center gap-10 px-6 py-4 bg-primary text-white rounded-3xl shadow-lg">
                                <div className="text-center">
                                    <p className="text-[10px] font-black uppercase tracking-widest opacity-60 mb-1">Total Rating</p>
                                    <div className="flex items-center gap-2">
                                        <Star className="w-5 h-5 text-yellow-400 fill-current" />
                                        <span className="text-2xl font-black">{worker.rating?.toFixed(1) || "0.0"}</span>
                                    </div>
                                </div>
                                <div className="w-px h-10 bg-white/20"></div>
                                <div className="text-center">
                                    <p className="text-[10px] font-black uppercase tracking-widest opacity-60 mb-1">Jobs Done</p>
                                    <p className="text-2xl font-black">{worker.jobsCompleted}</p>
                                </div>
                                <div className="w-px h-10 bg-white/20"></div>
                                <div className="flex-1 text-right">
                                    <p className="text-[10px] font-black uppercase tracking-widest opacity-60 mb-1">Activity</p>
                                    <span className="text-sm font-bold uppercase">{(worker as any).activityStatus}</span>
                                </div>
                            </div>
                        </div>
                    </div>

                    <div className="grid grid-cols-1 lg:grid-cols-2 gap-12">
                        {/* Info Sections */}
                        <div className="space-y-8">
                            <div>
                                <h3 className="text-sm font-black text-text uppercase tracking-widest mb-4 flex items-center gap-2">
                                    <FileText className="w-4 h-4 text-primary" /> Professional Bio
                                </h3>
                                <div className="p-5 bg-background border-l-4 border-primary rounded-xl text-sm leading-relaxed font-medium">
                                    {worker.serviceInfo?.bio || "No professional biography available for this provider."}
                                </div>
                            </div>

                            <div>
                                <h3 className="text-sm font-black text-text uppercase tracking-widest mb-4 flex items-center gap-2">
                                    <Briefcase className="w-4 h-4 text-primary" /> Experience & Skills
                                </h3>
                                <div className="space-y-4">
                                    <div className="p-5 bg-background rounded-xl border border-border/50">
                                        <p className="text-xs font-black text-text-light/60 uppercase mb-2">Years of Experience</p>
                                        <p className="text-sm font-bold text-text">{worker.serviceInfo?.experience || "Not specified"}</p>
                                    </div>
                                    <div className="p-5 bg-background rounded-xl border border-border/50">
                                        <p className="text-xs font-black text-text-light/60 uppercase mb-2">Working Hours</p>
                                        <p className="text-sm font-bold text-text">
                                            {worker.serviceInfo?.workingHours?.from || "9:00 AM"} to {worker.serviceInfo?.workingHours?.to || "5:00 PM"}
                                        </p>
                                    </div>
                                    <div className="p-5 bg-background rounded-xl border border-border/50">
                                        <p className="text-xs font-black text-text-light/60 uppercase mb-2">Service Jurisdictions</p>
                                        <p className="text-sm font-bold text-text">{worker.serviceAreas?.join(", ") || "Main location only"}</p>
                                    </div>
                                </div>
                            </div>
                        </div>

                        {/* Documents Section */}
                        <div className="space-y-8">
                            <h3 className="text-sm font-black text-text uppercase tracking-widest mb-4 flex items-center gap-2">
                                <ShieldCheck className="w-4 h-4 text-primary" /> Verification Documents
                            </h3>

                            <div className="grid grid-cols-2 gap-4">
                                {isFreelancer ? (
                                    <>
                                        <DocPreview label="ID Front" url={worker.idFrontUrl} />
                                        <DocPreview label="ID Back" url={worker.idBackUrl} />
                                        <DocPreview label="BRGY Clearance" url={worker.brgyClearanceUrl} />
                                    </>
                                ) : (
                                    <>
                                        <DocPreview label="Business Permit" url={worker.businessPermitUrl} />
                                        <DocPreview label="SECT Registration" url={worker.sectRegistrationUrl} />
                                    </>
                                )}
                                <DocPreview label="Face Scan" url={worker.faceScanUrl} />
                            </div>

                            {/* OCR Data */}
                            <div className="bg-text text-white p-6 rounded-3xl shadow-2xl">
                                <h4 className="text-[10px] font-black uppercase tracking-[0.2em] mb-6 flex items-center gap-2 text-primary">
                                    <Toolbox className="w-3 h-3" /> OCR Data Analytics
                                </h4>
                                {worker.verificationData ? (
                                    <div className="space-y-5">
                                        <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
                                            <OcrItem label="ID Type" value={worker.verificationData.detectedIdType} />
                                            <OcrItem label="Scanned Name" value={worker.verificationData.extractedName} />
                                            <OcrItem label="License #" value={worker.verificationData.extractedLicenseNumber} />
                                            <OcrItem label="Date of Birth" value={worker.verificationData.extractedDOB} />
                                        </div>
                                        <div className="pt-4 border-t border-white/10">
                                            <p className="text-[9px] font-black uppercase text-white/40 mb-2">Raw Data Dump</p>
                                            <pre className="text-[10px] bg-black/40 p-4 rounded-xl overflow-x-auto font-mono text-white/80 whitespace-pre-wrap max-h-32">
                                                {worker.verificationData.rawOcrText || "None"}
                                            </pre>
                                        </div>
                                    </div>
                                ) : (
                                    <div className="py-10 text-center text-white/40 font-bold italic">
                                        No OCR intelligence extracted for this provider.
                                    </div>
                                )}
                            </div>
                        </div>
                    </div>

                    {/* Footer Actions */}
                    <div className="mt-12 pt-8 border-t border-border/50 flex flex-wrap gap-4 items-center justify-between">
                        <div className="flex items-center gap-3">
                            <button
                                onClick={() => onStatusUpdate(worker, 'verified')}
                                className="flex items-center gap-2 px-6 py-3 bg-success text-white rounded-2xl text-sm font-black uppercase tracking-wider hover:scale-105 transition-all shadow-lg shadow-success/20 active:scale-95"
                            >
                                <Check className="w-4 h-4" /> Grant Verification
                            </button>
                            <button
                                onClick={() => onStatusUpdate(worker, 'rejected')}
                                className="flex items-center gap-2 px-6 py-3 bg-error text-white rounded-2xl text-sm font-black uppercase tracking-wider hover:scale-105 transition-all shadow-lg shadow-error/20 active:scale-95"
                            >
                                <XCircle className="w-4 h-4" /> Reject Credentials
                            </button>
                        </div>
                        <button
                            onClick={onClose}
                            className="px-6 py-3 bg-background border border-border rounded-2xl text-sm font-bold text-text-light hover:bg-border/30 transition-all font-bold"
                        >
                            Return to List
                        </button>
                    </div>
                </div>
            </div>
        </div>
    );
}

function DetailItem({ icon, label, value }: any) {
    return (
        <div className="space-y-1">
            <p className="text-[9px] font-black text-text-light/60 uppercase tracking-widest flex items-center gap-1.5">
                {icon} {label}
            </p>
            <p className="text-sm font-bold text-text truncate font-sans">{value}</p>
        </div>
    );
}

function DocPreview({ label, url }: { label: string, url?: string }) {
    return (
        <div className="space-y-2">
            <p className="text-[10px] font-black text-text-light/60 uppercase ml-1">{label}</p>
            {url ? (
                <div
                    onClick={() => window.open(url, '_blank')}
                    className="relative group aspect-[4/3] rounded-2xl overflow-hidden cursor-pointer border border-border/50 shadow-sm"
                >
                    <img src={url} alt={label} className="w-full h-full object-cover transition-transform group-hover:scale-110" />
                    <div className="absolute inset-0 bg-black/40 opacity-0 group-hover:opacity-100 flex items-center justify-center transition-opacity">
                        <Eye className="w-8 h-8 text-white" />
                    </div>
                </div>
            ) : (
                <div className="aspect-[4/3] rounded-2xl bg-background border border-dashed border-border flex items-center justify-center text-text-light/30 text-xs font-bold italic">
                    Missing
                </div>
            )}
        </div>
    );
}

function OcrItem({ label, value }: any) {
    return (
        <div>
            <p className="text-[9px] font-black text-white/40 uppercase mb-1">{label}</p>
            <p className="text-sm font-bold text-white bg-white/5 border border-white/10 p-2.5 rounded-xl truncate">{value || "Unrecognized"}</p>
        </div>
    );
}
