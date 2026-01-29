"use client";

import { motion } from "framer-motion";
import { Quote } from "lucide-react";

const testimonials = [
    {
        name: "Maria Santos",
        role: "Homeowner",
        comment: "SerBisU saved me when my kitchen sink broke at 7 PM. I found a plumber within 5 minutes who was literally just two blocks away!",
        rating: 5
    },
    {
        name: "Robert Diaz",
        role: "Electrician",
        comment: "As a skilled worker, this app has provided me with consistent work without the need for expensive advertising. Truly a game changer.",
        rating: 5
    },
    {
        name: "Elena G.",
        role: "Solo Parent",
        comment: "I love the peace of mind knowing all workers are verified. It makes it so much easier to allow service providers into my home.",
        rating: 4
    }
];

const Testimonials = () => {
    return (
        <section id="testimonials" className="py-24 bg-slate-50 overflow-hidden relative text-slate-900">
            {/* Decorative quotes icons background */}
            <div className="absolute top-10 right-10 opacity-[0.03] transform rotate-12 text-slate-900">
                <Quote size={200} fill="currentColor" />
            </div>

            <div className="container mx-auto px-6 relative z-10">
                <motion.div
                    initial={{ opacity: 0, y: 30 }}
                    whileInView={{ opacity: 1, y: 0 }}
                    viewport={{ once: true }}
                    className="text-center mb-16"
                >
                    <h2 className="text-4xl font-extrabold mb-4 text-slate-900">What Our Community Says</h2>
                    <p className="text-slate-600 max-w-2xl mx-auto font-medium">Helping homeowners find experts and skilled workers find opportunities.</p>
                </motion.div>

                <div className="grid md:grid-cols-3 gap-8">
                    {testimonials.map((t, i) => (
                        <motion.div
                            key={i}
                            initial={{ opacity: 0, x: i % 2 === 0 ? -30 : 30 }}
                            whileInView={{ opacity: 1, x: 0 }}
                            viewport={{ once: true }}
                            transition={{ delay: i * 0.1 }}
                            className="bg-white p-8 rounded-[2.5rem] shadow-sm border border-slate-100 flex flex-col justify-between hover:shadow-xl transition-shadow duration-300"
                        >
                            <div>
                                <div className="flex text-amber-500 mb-6">
                                    {Array.from({ length: 5 }).map((_, s) => (
                                        <span key={s} className={s < t.rating ? "fill-amber-500" : "text-slate-200"}>★</span>
                                    ))}
                                </div>
                                <p className="text-lg text-slate-800 mb-8 leading-relaxed font-medium">"{t.comment}"</p>
                            </div>
                            <div className="flex items-center gap-4 border-t border-slate-50 pt-6">
                                <div className="w-12 h-12 rounded-full bg-primary/10 flex items-center justify-center font-bold text-primary">
                                    {t.name.charAt(0)}
                                </div>
                                <div>
                                    <h5 className="font-bold text-slate-900">{t.name}</h5>
                                    <p className="text-xs text-slate-500 font-bold uppercase tracking-wider">{t.role}</p>
                                </div>
                            </div>
                        </motion.div>
                    ))}
                </div>
            </div>
        </section>
    );
};

export default Testimonials;
