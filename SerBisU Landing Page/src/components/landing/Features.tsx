"use client";

import { motion } from "framer-motion";
import { Wrench, Shield, Clock, MapPin, Search, Star } from "lucide-react";

const features = [
    {
        icon: <Search className="text-primary" size={28} />,
        title: "Find Near You",
        description: "Discover skilled workers and service providers in your local neighborhood instantly."
    },
    {
        icon: <Shield className="text-primary" size={28} />,
        title: "Verified Professionals",
        description: "Every worker undergoes a strict verification process for your safety and peace of mind."
    },
    {
        icon: <Clock className="text-primary" size={28} />,
        title: "Real-time Booking",
        description: "Schedule services at your convenience and track the progress in real-time."
    },
    {
        icon: <Wrench className="text-primary" size={28} />,
        title: "Wide Range of Services",
        description: "From plumbing and electrical works to home cleaning and professional tutoring."
    },
    {
        icon: <MapPin className="text-primary" size={28} />,
        title: "Eco-system",
        description: "Supporting local economies by connecting residents with neighborhood talent."
    },
    {
        icon: <Star className="text-primary" size={28} />,
        title: "Transparent Ratings",
        description: "Benefit from community reviews and ratings to choose the best service provider."
    }
];

const Features = () => {
    return (
        <section id="features" className="py-24 bg-white text-slate-900">
            <div className="container mx-auto px-6">
                <motion.div
                    initial={{ opacity: 0, y: 30 }}
                    whileInView={{ opacity: 1, y: 0 }}
                    viewport={{ once: true }}
                    className="text-center max-w-3xl mx-auto mb-16"
                >
                    <h2 className="text-primary text-sm font-bold uppercase tracking-[0.2em] mb-4">Why Choose SerBisU</h2>
                    <h3 className="text-4xl md:text-5xl font-extrabold mb-6 text-slate-900">Built for convenience, <br />trusted for quality.</h3>
                    <p className="text-slate-600 text-lg">
                        SerBisU is more than just an app; it's a community-driven platform designed to make daily tasks easier while empowering local skilled workers.
                    </p>
                </motion.div>

                <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-8">
                    {features.map((feature, index) => (
                        <motion.div
                            key={index}
                            initial={{ opacity: 0, y: 20 }}
                            whileInView={{ opacity: 1, y: 0 }}
                            viewport={{ once: true }}
                            transition={{ delay: index * 0.1 }}
                            className="p-8 rounded-3xl border border-slate-100 hover:border-primary/20 hover:shadow-2xl hover:shadow-primary/5 transition-all group bg-slate-50/50"
                        >
                            <div className="w-16 h-16 rounded-2xl bg-white shadow-sm flex items-center justify-center mb-6 group-hover:scale-110 transition-transform">
                                {feature.icon}
                            </div>
                            <h4 className="text-xl font-bold mb-3 text-slate-900">{feature.title}</h4>
                            <p className="text-slate-600 leading-relaxed">
                                {feature.description}
                            </p>
                        </motion.div>
                    ))}
                </div>
            </div>
        </section>
    );
};

export default Features;
