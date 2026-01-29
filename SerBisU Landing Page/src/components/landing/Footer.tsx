"use client";

import React from "react";
import Link from "next/link";
import Image from "next/image";
import { Facebook, Twitter, Instagram, Mail, Phone, MapPin } from "lucide-react";

const Footer = () => {
    return (
        <footer className="bg-slate-900 text-slate-300 pt-20 pb-10">
            <div className="container mx-auto px-6">
                <div className="grid md:grid-cols-4 gap-12 mb-16">
                    <div className="col-span-1 md:col-span-1">
                        <Link href="/" className="flex items-center gap-2 mb-6">
                            <Image
                                src="/logo.png"
                                alt="SerBisU Logo"
                                width={32}
                                height={32}
                                className="brightness-125"
                            />
                            <span className="text-xl font-bold text-white tracking-tight">SerBisU</span>
                        </Link>
                        <p className="text-sm leading-relaxed mb-6">
                            Empowering communities by connecting homeowners with verified local skilled workers. Serving the Philippines with excellence.
                        </p>
                        <div className="flex gap-4">
                            <Link href="#" className="w-8 h-8 rounded-full bg-white/5 flex items-center justify-center hover:bg-primary transition-colors">
                                <Facebook size={16} />
                            </Link>
                            <Link href="#" className="w-8 h-8 rounded-full bg-white/5 flex items-center justify-center hover:bg-primary transition-colors">
                                <Twitter size={16} />
                            </Link>
                            <Link href="#" className="w-8 h-8 rounded-full bg-white/5 flex items-center justify-center hover:bg-primary transition-colors">
                                <Instagram size={16} />
                            </Link>
                        </div>
                    </div>

                    <div>
                        <h6 className="text-white font-bold mb-6">Quick Links</h6>
                        <ul className="space-y-4 text-sm">
                            <li><Link href="#features" className="hover:text-white transition-colors">Features</Link></li>
                            <li><Link href="#how-it-works" className="hover:text-white transition-colors">How it Works</Link></li>
                            <li><Link href="#testimonials" className="hover:text-white transition-colors">Testimonials</Link></li>
                            <li><Link href="#" className="hover:text-white transition-colors">Privacy Policy</Link></li>
                        </ul>
                    </div>

                    <div>
                        <h6 className="text-white font-bold mb-6">Support</h6>
                        <ul className="space-y-4 text-sm">
                            <li><Link href="#" className="hover:text-white transition-colors">Help Center</Link></li>
                            <li><Link href="#" className="hover:text-white transition-colors">Terms of Service</Link></li>
                            <li><Link href="#" className="hover:text-white transition-colors">Become a Partner</Link></li>
                            <li><Link href="#" className="hover:text-white transition-colors">Cookie Policy</Link></li>
                        </ul>
                    </div>

                    <div>
                        <h6 className="text-white font-bold mb-6">Contact Us</h6>
                        <ul className="space-y-4 text-sm">
                            <li className="flex items-center gap-3">
                                <Mail size={16} className="text-primary" />
                                <span>support@serbisu.com</span>
                            </li>
                            <li className="flex items-center gap-3">
                                <Phone size={16} className="text-primary" />
                                <span>+63 912 345 6789</span>
                            </li>
                            <li className="flex items-center gap-3">
                                <MapPin size={16} className="text-primary" />
                                <span>Metro Manila, Philippines</span>
                            </li>
                        </ul>
                    </div>
                </div>

                <div className="border-t border-white/5 pt-10 flex flex-col md:flex-row justify-between items-center gap-6">
                    <p className="text-xs text-slate-500">
                        © {new Date().getFullYear()} SerBisU App. All rights reserved.
                    </p>
                    <div className="flex gap-6 text-xs text-slate-500">
                        <Link href="#" className="hover:text-white">Built with Love in PH</Link>
                    </div>
                </div>
            </div>
        </footer>
    );
};

export default Footer;
