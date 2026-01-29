"use client";

import { useEffect, useRef } from "react";
import { collection, onSnapshot, query, where, orderBy, addDoc, serverTimestamp, Timestamp } from "firebase/firestore";
import { db } from "@/lib/firebase";

/**
 * This component listens to other collections in the database and 
 * automatically generates admin notifications when important events happen.
 * It acts as a client-side "Cloud Function" for demonstration purposes.
 */
export default function RealTimeTriggers() {
    const isMounted = useRef(false);
    const startTime = useRef(Timestamp.now());

    useEffect(() => {
        if (isMounted.current) return;
        isMounted.current = true;

        console.log("System Monitor: Active and listening for new events...");

        // 1. Listen for New Support Requests
        const supportQuery = query(
            collection(db, "support_requests"),
            where("createdAt", ">", startTime.current)
        );

        const unsubSupport = onSnapshot(supportQuery, (snapshot) => {
            snapshot.docChanges().forEach(async (change) => {
                if (change.type === "added") {
                    const data = change.doc.data();
                    await addDoc(collection(db, "admin_notifications"), {
                        title: "New Support Ticket",
                        message: `${data.userName || 'User'} submitted a ticket: "${data.subject}"`,
                        type: data.priority === 'high' ? 'error' : 'warning',
                        read: false,
                        createdAt: serverTimestamp()
                    });
                }
            });
        });

        // 2. Listen for New Worker Registrations (Pending Verification)
        const workerQuery = query(
            collection(db, "skilled_workers"),
            where("createdAt", ">", startTime.current) // Assuming workers have createdAt
        );

        const unsubWorkers = onSnapshot(workerQuery, (snapshot) => {
            snapshot.docChanges().forEach(async (change) => {
                if (change.type === "added") {
                    const data = change.doc.data();
                    if (data.status === 'pending' || !data.isVerified) {
                        await addDoc(collection(db, "admin_notifications"), {
                            title: "Worker Application",
                            message: `${data.fullName} registered and is pending verification.`,
                            type: 'info',
                            read: false,
                            createdAt: serverTimestamp()
                        });
                    }
                }
            });
        });

        // 3. Listen for New Bookings
        const bookingQuery = query(
            collection(db, "bookings"),
            where("createdAt", ">", startTime.current)
        );

        const unsubBookings = onSnapshot(bookingQuery, (snapshot) => {
            snapshot.docChanges().forEach(async (change) => {
                if (change.type === "added") {
                    const data = change.doc.data();
                    await addDoc(collection(db, "admin_notifications"), {
                        title: "New Booking Received",
                        message: `Service booked: ${data.serviceName} by ${data.clientName || 'Homeowner'}.`,
                        type: 'success',
                        read: false,
                        createdAt: serverTimestamp()
                    });
                }
            });
        });

        return () => {
            unsubSupport();
            unsubWorkers();
            unsubBookings();
        };
    }, []);

    return null; // This component renders nothing
}
