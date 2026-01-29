"use client";

import Link from "next/link";
import Navbar from "@/components/landing/Navbar";
import Hero from "@/components/landing/Hero";
import Features from "@/components/landing/Features";
import Testimonials from "@/components/landing/Testimonials";
import Footer from "@/components/landing/Footer";
import { motion } from "framer-motion";
import { Search, Clock, ShieldCheck, Star, Zap } from "lucide-react";

export default function Home() {
  return (
    <main className="min-h-screen">
      <Navbar />
      <Hero />
      <Features />

      {/* How it Works Section */}
      <section id="how-it-works" className="py-24 bg-slate-50 text-slate-900">
        <div className="container mx-auto px-6">
          <motion.div
            initial={{ opacity: 0, y: 30 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            className="text-center mb-16"
          >
            <h2 className="text-primary text-sm font-bold uppercase tracking-[0.2em] mb-4">The Process</h2>
            <h3 className="text-4xl md:text-5xl font-extrabold mb-6">How SerBisU Works</h3>
            <p className="text-slate-600 max-w-2xl mx-auto text-lg">
              Getting things done is easier than ever. Follow these three simple steps to start using our services.
            </p>
          </motion.div>

          <div className="grid md:grid-cols-3 gap-12 relative">
            {/* Connecting line for desktop */}
            <div className="hidden md:block absolute top-1/2 left-0 w-full h-0.5 bg-primary/10 -translate-y-1/2 z-0"></div>

            {[
              {
                step: "01",
                title: "Search & Discover",
                desc: "Browse through a wide variety of services or search for a specific skill you need near your location.",
                icon: <Search className="text-white" size={24} />
              },
              {
                step: "02",
                title: "Select & Book",
                desc: "Choose from our verified professionals, check their ratings, and book a schedule that works for you.",
                icon: <Clock className="text-white" size={24} />
              },
              {
                step: "03",
                title: "Job Completed",
                desc: "Relax while our expert handles the task. Pay securely through the app once you're satisfied.",
                icon: <ShieldCheck className="text-white" size={24} />
              }
            ].map((item, i) => (
              <motion.div
                key={i}
                initial={{ opacity: 0, y: 40 }}
                whileInView={{ opacity: 1, y: 0 }}
                transition={{ delay: i * 0.2 }}
                viewport={{ once: true }}
                className="relative z-10 flex flex-col items-center text-center group"
              >
                <div className="w-20 h-20 rounded-3xl bg-primary shadow-xl shadow-primary/20 flex items-center justify-center mb-8 transform group-hover:scale-110 transition-transform duration-300">
                  {item.icon}
                  <span className="absolute -top-3 -right-3 w-8 h-8 rounded-full bg-slate-900 border-4 border-slate-50 text-[10px] font-bold flex items-center justify-center text-white">
                    {item.step}
                  </span>
                </div>
                <h4 className="text-2xl font-bold mb-4">{item.title}</h4>
                <p className="text-slate-600 leading-relaxed font-medium">
                  {item.desc}
                </p>
              </motion.div>
            ))}
          </div>
        </div>
      </section>

      {/* App Download CTA Block */}
      <section className="py-24 bg-primary/5">
        <div className="container mx-auto px-6">
          <motion.div
            initial={{ opacity: 0, y: 40 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true }}
            transition={{ duration: 0.8 }}
            className="bg-gradient-to-br from-primary to-primary-dark rounded-[4rem] p-10 md:p-24 text-white flex flex-col items-center text-center relative overflow-hidden shadow-[0_40px_100px_-20px_rgba(37,99,235,0.4)]"
          >
            {/* Background design */}
            <div className="absolute top-0 left-0 w-full h-full opacity-10 pointer-events-none">
              <div className="absolute -top-24 -right-24 w-96 h-96 border-[40px] border-white rounded-full"></div>
              <div className="absolute -bottom-48 -left-48 w-[500px] h-[500px] border-[60px] border-white rounded-full"></div>
            </div>

            <h2 className="text-4xl md:text-7xl font-black mb-8 relative z-10 leading-tight">
              Ready to simplify <br />your daily life?
            </h2>
            <p className="text-xl md:text-2xl text-white/80 mb-14 max-w-3xl relative z-10 leading-relaxed">
              Join thousands of Filipinos who are getting things done smarter, faster, and more securely with SerBisU.
            </p>
            <div className="flex relative z-10 w-full justify-center">
              <Link
                href="https://play.google.com/store/apps/details?id=com.serbisu.app"
                target="_blank"
                className="bg-white text-primary px-12 py-6 rounded-[2rem] font-black shadow-2xl hover:bg-slate-50 transition-all flex items-center justify-center gap-4 group hover:scale-110 active:scale-95 text-xl"
              >
                <img
                  src="https://upload.wikimedia.org/wikipedia/commons/7/78/Google_Play_Store_badge_EN.svg"
                  alt="Google Play"
                  className="h-10 transition-transform group-hover:scale-110"
                />
                Get it on Google Play
              </Link>
            </div>
          </motion.div>
        </div>
      </section>

      <Testimonials />

      {/* Professional Partner Section */}
      <section className="py-32 bg-white text-slate-900 border-t border-slate-100 relative overflow-hidden">
        <div className="container mx-auto px-6 relative z-10">
          <div className="flex flex-col lg:flex-row items-center justify-between gap-24">
            <motion.div
              initial={{ opacity: 0, x: -50 }}
              whileInView={{ opacity: 1, x: 0 }}
              viewport={{ once: true }}
              transition={{ duration: 0.8 }}
              className="lg:w-1/2"
            >
              <div className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-primary/10 text-primary text-sm font-bold uppercase tracking-widest mb-8">
                <span className="w-2 h-2 rounded-full bg-primary animate-ping"></span>
                <span>SerBisU for Professionals</span>
              </div>
              <h2 className="text-4xl md:text-6xl font-black mb-8 leading-tight text-slate-900">
                Turn your skills into <br /><span className="text-primary">real earnings.</span>
              </h2>
              <p className="text-xl text-slate-600 mb-12 max-w-xl leading-relaxed">
                Join our premium network of service providers. We don't just find you jobs; we help you build a professional brand that customers trust.
              </p>

              <div className="flex flex-col sm:flex-row gap-6">
                <button className="px-10 py-5 bg-slate-900 text-white rounded-[1.5rem] font-black hover:bg-black transition-all shadow-xl hover:shadow-2xl transform hover:-translate-y-1">
                  Start Your Journey
                </button>
                <button className="px-10 py-5 border-2 border-slate-200 text-slate-900 rounded-[1.5rem] font-black hover:bg-slate-50 transition-all">
                  Partner Story
                </button>
              </div>

              <div className="mt-16 grid grid-cols-3 gap-8 pt-12 border-t border-slate-100">
                {[
                  { label: "Providers", val: "800+" },
                  { label: "Earnings", val: "₱2M+" },
                  { label: "Rating", val: "4.9/5" }
                ].map((stat, i) => (
                  <div key={i}>
                    <p className="text-3xl font-black text-slate-900">{stat.val}</p>
                    <p className="text-sm text-slate-500 font-bold uppercase tracking-wider">{stat.label}</p>
                  </div>
                ))}
              </div>
            </motion.div>

            <motion.div
              initial={{ opacity: 0, scale: 0.8 }}
              whileInView={{ opacity: 1, scale: 1 }}
              viewport={{ once: true }}
              transition={{ duration: 0.8 }}
              className="lg:w-1/2 relative"
            >
              <div className="grid grid-cols-2 gap-6 pt-12">
                <div className="space-y-6">
                  <div className="aspect-[4/5] bg-slate-50 rounded-[3rem] border-2 border-slate-100 p-8 flex flex-col justify-end group hover:border-primary/20 transition-colors">
                    <div className="w-14 h-14 bg-white rounded-2xl shadow-xl flex items-center justify-center text-primary mb-auto group-hover:scale-110 transition-transform">
                      <Zap size={28} className="fill-primary" />
                    </div>
                    <p className="text-xs font-black uppercase tracking-widest text-primary mb-2">Efficiency</p>
                    <p className="text-2xl font-black text-slate-900 leading-tight">Instant Job Alerts</p>
                  </div>
                  <div className="aspect-square bg-blue-600 rounded-[3.5rem] p-8 text-white shadow-2xl shadow-blue-600/30 transform hover:scale-105 transition-transform">
                    <ShieldCheck size={40} className="mb-6" />
                    <p className="text-2xl font-black leading-tight">Guaranteed Payments</p>
                  </div>
                </div>
                <div className="space-y-6 -translate-y-12">
                  <div className="aspect-square bg-slate-900 rounded-[3.5rem] p-8 text-white shadow-2xl transform hover:scale-105 transition-transform">
                    <Clock size={40} className="mb-6 text-primary" />
                    <p className="text-2xl font-black leading-tight">Flexible Hours</p>
                  </div>
                  <div className="aspect-[4/5] bg-slate-50 rounded-[3rem] border-2 border-slate-100 p-8 flex flex-col justify-end group hover:border-primary/20 transition-colors">
                    <div className="w-14 h-14 bg-white rounded-2xl shadow-xl flex items-center justify-center text-primary mb-auto group-hover:scale-110 transition-transform">
                      <Star size={28} className="fill-primary" />
                    </div>
                    <p className="text-xs font-black uppercase tracking-widest text-primary mb-2">Growth</p>
                    <p className="text-2xl font-black text-slate-900 leading-tight">Premium Brand Trust</p>
                  </div>
                </div>
              </div>

              {/* Decorative blobs */}
              <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-full h-full bg-primary/5 rounded-full blur-[100px] -z-10"></div>
            </motion.div>
          </div>
        </div>
      </section>

      <Footer />
    </main>
  );
}
