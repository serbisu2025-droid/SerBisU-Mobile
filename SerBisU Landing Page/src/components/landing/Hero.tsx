"use client";

import React from "react";
import { motion } from "framer-motion";
import { ArrowRight, Smartphone, Star, ShieldCheck, Zap } from "lucide-react";
import Link from "next/link";
import Image from "next/image";

const Hero = () => {
    return (
        <section className="relative pt-32 pb-20 md:pt-48 md:pb-32 overflow-hidden hero-gradient">
            <div className="container mx-auto px-6 relative z-10">
                <div className="flex flex-col md:flex-row items-center gap-12 text-center md:text-left">
                    <motion.div
                        initial={{ opacity: 0, x: -50 }}
                        animate={{ opacity: 1, x: 0 }}
                        transition={{ duration: 0.8, ease: "easeOut" }}
                        className="md:w-1/2"
                    >
                        <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-primary/10 text-primary text-xs font-bold uppercase tracking-wider mb-6">
                            <Zap size={14} className="fill-primary" />
                            <span>Available in the Philippines</span>
                        </div>
                        <h1 className="text-5xl md:text-7xl font-extrabold leading-tight mb-8">
                            Your Daily Needs, <br />
                            <span className="text-primary">Simplified.</span>
                        </h1>
                        <p className="text-lg md:text-xl text-text-muted mb-10 max-w-xl">
                            From repair services to professional skills, SerBisU connects you with trusted local experts instantly. Convenience at your fingertips.
                        </p>
                        <div className="flex flex-col sm:flex-row items-center gap-4">
                            <Link
                                href="https://play.google.com/store/apps/details?id=com.serbisu.app"
                                target="_blank"
                                className="w-full sm:w-auto px-8 py-4 bg-primary text-white rounded-2xl font-bold shadow-2xl shadow-primary/30 hover:bg-primary-dark transition-all flex items-center justify-center gap-2 transform hover:-translate-y-1"
                            >
                                Get it on Play Store
                                <ArrowRight size={20} />
                            </Link>
                            <div className="flex items-center gap-4 py-2">
                                <div className="flex -space-x-3">
                                    {[1, 2, 3, 4].map((i) => (
                                        <div key={i} className="w-10 h-10 rounded-full border-2 border-background bg-slate-200 overflow-hidden ring-2 ring-primary/10">
                                            <div className="w-full h-full bg-primary/20 flex items-center justify-center text-[10px] font-bold">
                                                U{i}
                                            </div>
                                        </div>
                                    ))}
                                </div>
                                <div className="text-left">
                                    <div className="flex text-amber-500">
                                        {[1, 2, 3, 4, 5].map((s) => (
                                            <Star key={s} size={14} fill="currentColor" />
                                        ))}
                                    </div>
                                    <p className="text-xs font-medium text-text-muted leading-tight">
                                        Trusted by 5k+ users
                                    </p>
                                </div>
                            </div>
                        </div>
                    </motion.div>

                    <motion.div
                        initial={{ opacity: 0, scale: 0.8 }}
                        animate={{ opacity: 1, scale: 1 }}
                        transition={{ duration: 1, delay: 0.2 }}
                        className="md:w-1/2 relative"
                    >
                        {/* Background Decorations */}
                        <div className="absolute -top-20 -right-20 w-64 h-64 bg-primary/10 rounded-full blur-3xl -z-10 animate-pulse"></div>
                        <div className="absolute -bottom-10 -left-10 w-48 h-48 bg-accent/10 rounded-full blur-3xl -z-10 animate-pulse delay-700"></div>

                        {/* App Mockup Rendering */}
                        <div className="relative mx-auto w-[280px] md:w-[320px] aspect-[9/19] bg-slate-900 rounded-[3rem] border-[8px] border-slate-800 shadow-2xl overflow-hidden animate-float">
                            {/* Screen Content Mockup */}
                            <div className="w-full h-full bg-white relative">
                                <div className="absolute top-0 left-0 right-0 h-6 bg-slate-900 flex justify-center">
                                    <div className="w-1/3 h-full bg-slate-800 rounded-b-xl"></div>
                                </div>
                                <div className="pt-12 px-4">
                                    <div className="h-8 w-1/2 bg-slate-100 rounded mb-4"></div>
                                    <div className="flex gap-2 overflow-hidden mb-6">
                                        {[1, 2, 3].map(i => <div key={i} className="min-w-[80px] h-24 bg-primary/5 rounded-xl"></div>)}
                                    </div>
                                    <div className="space-y-4">
                                        {[1, 2, 3, 4].map(i => (
                                            <div key={i} className="flex gap-3 p-3 border border-slate-100 rounded-xl">
                                                <div className="w-12 h-12 bg-slate-100 rounded-lg"></div>
                                                <div className="flex-1 space-y-2">
                                                    <div className="h-3 w-3/4 bg-slate-100 rounded"></div>
                                                    <div className="h-2 w-1/2 bg-slate-50 rounded"></div>
                                                </div>
                                            </div>
                                        ))}
                                    </div>
                                </div>
                            </div>
                        </div>

                        {/* Float Cards */}
                        <motion.div
                            animate={{ y: [0, -15, 0] }}
                            transition={{ duration: 4, repeat: Infinity, ease: "easeInOut" }}
                            className="absolute -right-4 top-20 glass p-4 rounded-2xl shadow-xl flex items-center gap-3 z-20 border-white/40"
                        >
                            <div className="w-10 h-10 rounded-full bg-green-500/20 flex items-center justify-center text-green-600">
                                <ShieldCheck size={24} />
                            </div>
                            <div>
                                <p className="text-[10px] text-text-muted font-bold uppercase tracking-wider">Verification</p>
                                <p className="text-sm font-bold">Trusted Experts</p>
                            </div>
                        </motion.div>

                        <motion.div
                            animate={{ y: [0, 15, 0] }}
                            transition={{ duration: 5, repeat: Infinity, ease: "easeInOut", delay: 1 }}
                            className="absolute -left-12 bottom-20 glass p-4 rounded-2xl shadow-xl flex items-center gap-3 z-20 border-white/40"
                        >
                            <div className="w-10 h-10 rounded-full bg-primary/20 flex items-center justify-center text-primary">
                                <Smartphone size={24} />
                            </div>
                            <div>
                                <p className="text-[10px] text-text-muted font-bold uppercase tracking-wider">Accessibility</p>
                                <p className="text-sm font-bold">Mobile First</p>
                            </div>
                        </motion.div>
                    </motion.div>
                </div>
            </div>
        </section>
    );
};

export default Hero;
