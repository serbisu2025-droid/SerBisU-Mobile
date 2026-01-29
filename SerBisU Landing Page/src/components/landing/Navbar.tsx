"use client";

import React, { useState, useEffect } from "react";
import Link from "next/link";
import { Menu, X } from "lucide-react";


const Navbar = () => {
    const [isScrolled, setIsScrolled] = useState(false);
    const [isMobileMenuOpen, setIsMobileMenuOpen] = useState(false);

    useEffect(() => {
        const handleScroll = () => {
            setIsScrolled(window.scrollY > 50);
        };
        window.addEventListener("scroll", handleScroll);
        return () => window.removeEventListener("scroll", handleScroll);
    }, []);

    const navTextColor = isScrolled ? "text-black" : "text-white";
    const navBgColor = isScrolled ? "bg-white" : "bg-slate-900";

    return (
        <nav
            className={`fixed top-0 left-0 right-0 z-50 transition-all duration-500 ${navBgColor} ${isScrolled ? "py-2 shadow-xl border-b border-slate-100" : "py-4 shadow-lg"
                }`}
        >


            <div className="container mx-auto px-6 flex items-center justify-between">
                <Link href="/" className="flex items-center gap-2 group">
                    <div className="relative overflow-hidden rounded-xl shadow-2xl transition-transform group-hover:scale-110">
                        <img
                            src="/logo.png"
                            alt="SerBisU"
                            width={44}
                            height={44}
                            className="transition-transform duration-500 object-contain bg-white/10 p-1 rounded-lg"
                        />
                    </div>
                    <span className={`text-2xl font-black tracking-tight transition-colors duration-500 ${isScrolled ? "text-black" : "text-white"}`}>
                        SerBisU
                    </span>
                </Link>


                {/* Desktop Menu */}
                <div className="hidden md:flex items-center gap-10">
                    <Link
                        href="#features"
                        className={`text-sm font-bold uppercase tracking-widest hover:text-primary transition-all relative overflow-hidden group ${navTextColor}`}
                    >
                        Features
                        <span className="absolute bottom-0 left-0 w-full h-0.5 bg-primary transform scale-x-0 group-hover:scale-x-100 transition-transform origin-left"></span>
                    </Link>
                    <Link
                        href="#how-it-works"
                        className={`text-sm font-bold uppercase tracking-widest hover:text-primary transition-all relative overflow-hidden group ${navTextColor}`}
                    >
                        How it Works
                        <span className="absolute bottom-0 left-0 w-full h-0.5 bg-primary transform scale-x-0 group-hover:scale-x-100 transition-transform origin-left"></span>
                    </Link>
                    <Link
                        href="#testimonials"
                        className={`text-sm font-bold uppercase tracking-widest hover:text-primary transition-all relative overflow-hidden group ${navTextColor}`}
                    >
                        Testimonials
                        <span className="absolute bottom-0 left-0 w-full h-0.5 bg-primary transform scale-x-0 group-hover:scale-x-100 transition-transform origin-left"></span>
                    </Link>
                    <Link
                        href="https://play.google.com/store/apps/details?id=com.serbisu.app"
                        target="_blank"
                        className={`px-8 py-3 rounded-2xl text-sm font-bold shadow-2xl transition-all transform hover:scale-105 active:scale-95 ${isScrolled
                            ? "bg-primary text-white hover:bg-primary-dark"
                            : "bg-white text-primary hover:bg-slate-50"
                            }`}
                    >
                        Download App
                    </Link>
                </div>

                {/* Mobile Toggle */}
                <button
                    className={`md:hidden p-2 transition-colors duration-500 ${navTextColor}`}
                    onClick={() => setIsMobileMenuOpen(!isMobileMenuOpen)}
                >
                    {isMobileMenuOpen ? <X size={32} /> : <Menu size={32} />}
                </button>
            </div>


            {/* Mobile Menu */}
            {isMobileMenuOpen && (
                <div className="md:hidden absolute top-full left-0 right-0 glass shadow-2xl border-t border-slate-100 p-8 flex flex-col gap-6 animate-in slide-in-from-top-10 duration-500 text-slate-900 mx-4 mt-2 rounded-[2rem]">
                    <Link
                        href="#features"
                        className="text-xl font-black py-4 border-b border-slate-100 flex justify-between items-center"
                        onClick={() => setIsMobileMenuOpen(false)}
                    >
                        Features
                        <X size={16} className="opacity-20" />
                    </Link>
                    <Link
                        href="#how-it-works"
                        className="text-xl font-black py-4 border-b border-slate-100 flex justify-between items-center"
                        onClick={() => setIsMobileMenuOpen(false)}
                    >
                        How it Works
                        <X size={16} className="opacity-20" />
                    </Link>
                    <Link
                        href="#testimonials"
                        className="text-xl font-black py-4 border-b border-slate-100 flex justify-between items-center"
                        onClick={() => setIsMobileMenuOpen(false)}
                    >
                        Testimonials
                        <X size={16} className="opacity-20" />
                    </Link>
                    <Link
                        href="https://play.google.com/store/apps/details?id=com.serbisu.app"
                        target="_blank"
                        className="w-full text-center py-5 bg-primary text-white rounded-[1.5rem] font-bold mt-4 shadow-2xl shadow-primary/30 text-lg"
                        onClick={() => setIsMobileMenuOpen(false)}
                    >
                        Download on Play Store
                    </Link>
                </div>
            )}
        </nav>
    );
};

export default Navbar;
