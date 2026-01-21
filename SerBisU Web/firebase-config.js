// Firebase configuration
const firebaseConfig = {
    apiKey: "AIzaSyBTnQMZTQ5lw0ZQmuP7KjmpIzUjMLOLWUU",
    authDomain: "serbisu-d3fef.firebaseapp.com",
    projectId: "serbisu-d3fef",
    storageBucket: "serbisu-d3fef.firebasestorage.app",
    messagingSenderId: "795888443068",
    appId: "1:795888443068:web:a71c62e314ff04857e7ab9"
};

// Initialize Firebase
firebase.initializeApp(firebaseConfig);

// Get Firestore instance
const db = firebase.firestore();

// Function to fetch skilled workers
async function fetchSkilledWorkers() {
    try {
        const snapshot = await db.collection('skilled_workers').get();
        const providers = [];

        snapshot.forEach((doc) => {
            const data = doc.data();

            // Extract location data properly
            let locationData = 'No location';
            if (data.location) {
                if (typeof data.location === 'object') {
                    // Check if it has address directly
                    if (data.location.address) {
                        locationData = data.location.address;
                    }
                    // Check if it has formatted_address (common in Google Maps data)
                    else if (data.location.formatted_address) {
                        locationData = data.location.formatted_address;
                    }
                    // Check for address components
                    else {
                        const addressParts = [];
                        if (data.location.city) addressParts.push(data.location.city);
                        if (data.location.state) addressParts.push(data.location.state);
                        if (data.location.country) addressParts.push(data.location.country);

                        if (addressParts.length > 0) {
                            locationData = addressParts.join(', ');
                        }
                        // If we still don't have address parts but have coordinates
                        else if (data.location.latitude && data.location.longitude) {
                            locationData = `${data.location.latitude}, ${data.location.longitude}`;
                        }
                    }
                } else if (typeof data.location === 'string') {
                    locationData = data.location;
                }
            }

            // Get service type from the right field
            let serviceType = 'Not specified';
            if (data.serviceType) {
                serviceType = data.serviceType;
            } else if (data.serviceInfo && data.serviceInfo.serviceType) {
                serviceType = data.serviceInfo.serviceType;
            }

            // Get the correct name
            let fullName = 'No Name';
            if (data.personalInfo && data.personalInfo.fullName) {
                fullName = data.personalInfo.fullName;
            } else if (data.fullName) {
                fullName = data.fullName;
            }

            // Get status with a proper default
            let status = 'Inactive';
            if (data.status) {
                status = data.status;
            } else if (data.isActive) {
                status = data.isActive ? 'Active' : 'Inactive';
            }

            // Get correct profile image
            let profileImage = '../assets/default_profile.png';
            if (data.profileImage) {
                profileImage = data.profileImage;
            } else if (data.personalInfo && data.personalInfo.profileImage) {
                profileImage = data.personalInfo.profileImage;
            }

            // Get total completed jobs
            let jobsCompleted = 0;
            if (data.orders) {
                jobsCompleted = data.orders;
            } else if (data.jobsCompleted) {
                jobsCompleted = data.jobsCompleted;
            } else if (data.completedJobs) {
                jobsCompleted = data.completedJobs;
            }

            providers.push({
                id: doc.id,
                fullName: fullName,
                serviceType: serviceType,
                location: locationData,
                rating: data.rating || 0,
                jobsCompleted: jobsCompleted,
                isVerified: data.isVerified || false,
                status: status,
                profileImage: profileImage,
                // Additional data for detailed view
                bio: data.serviceInfo?.bio || data.bio || '',
                experience: data.serviceInfo?.experience || data.experience || '',
                serviceAreas: data.serviceAreas || data.serviceArea || 'Not specified',
                workingHours: data.workingHours || { from: '9:00 AM', to: '5:00 PM' }
            });
        });

        console.log('Fetched providers:', providers);
        return providers;
    } catch (error) {
        console.error('Error fetching skilled workers:', error);
        return [];
    }
}

// Function to update skilled worker status
async function updateSkilledWorkerStatus(workerId, newStatus) {
    try {
        await db.collection('skilled_workers').doc(workerId).update({
            status: newStatus
        });
        return true;
    } catch (error) {
        console.error('Error updating skilled worker status:', error);
        return false;
    }
}

// Function to delete skilled worker
async function deleteSkilledWorker(workerId) {
    try {
        await db.collection('skilled_workers').doc(workerId).delete();
        return true;
    } catch (error) {
        console.error('Error deleting skilled worker:', error);
        return false;
    }
}

// ========== LOGGING FUNCTIONS ==========

// Function to log user activity
async function logActivity(userId, event, level = 'INFO', category = 'User', source = 'User Service', details = {}) {
    try {
        // Get IP address from ipify API
        let ip = '';
        try {
            const response = await fetch('https://api.ipify.org?format=json');
            const data = await response.json();
            ip = data.ip;
        } catch (ipError) {
            console.error('Error getting IP address:', ipError);
            ip = 'Unknown';
        }

        // Create log entry
        const logEntry = {
            userId: userId || 'anonymous',
            event: event,
            level: level.toUpperCase(),
            category: category,
            source: source,
            ipAddress: ip,
            userAgent: navigator.userAgent,
            timestamp: firebase.firestore.FieldValue.serverTimestamp(),
            details: details
        };

        // Store in Firestore
        await db.collection('logs').add(logEntry);
        console.log('Activity logged:', event);
        return true;
    } catch (error) {
        console.error('Error logging activity:', error);
        return false;
    }
}

// Function to fetch logs
async function fetchLogs(filters = {}) {
    try {
        console.log('Fetching logs with filters:', filters);

        let query = db.collection('logs').orderBy('timestamp', 'desc');

        // Apply date filters only
        if (filters.startDate) {
            const startDate = new Date(filters.startDate);
            startDate.setHours(0, 0, 0, 0);
            query = query.where('timestamp', '>=', startDate);
        }

        if (filters.endDate) {
            const endDate = new Date(filters.endDate);
            endDate.setHours(23, 59, 59, 999);
            query = query.where('timestamp', '<=', endDate);
        }

        // Limit to 500 most recent logs to get a larger dataset
        if (!filters.noLimit) {
            query = query.limit(500);
        }

        console.log('Executing Firestore query:', query);
        const snapshot = await query.get();
        console.log('Query returned', snapshot.size, 'results');

        // Process logs
        let logs = [];
        snapshot.forEach(doc => {
            const data = doc.data();

            // Format the timestamp
            let formattedTimestamp = 'Unknown time';
            if (data.timestamp) {
                const timestamp = data.timestamp.toDate();
                formattedTimestamp = timestamp.toLocaleString();
            }

            logs.push({
                id: doc.id,
                timestamp: formattedTimestamp,
                rawTimestamp: data.timestamp,
                level: data.level || 'INFO',
                category: data.category || 'System',
                source: data.source || 'Unknown',
                event: data.event || 'Unknown event',
                ipAddress: data.ipAddress || 'Unknown',
                userId: data.userId || 'anonymous',
                userAgent: data.userAgent || 'Unknown',
                deviceId: data.deviceId || 'Unknown',
                details: data.details || {}
            });
        });

        // Add user info to log records for better display
        logs = logs.map(log => {
            // Create a user-friendly display string for the log
            let userInfo = 'Unknown User';
            if (log.details) {
                if (log.details.displayName && log.details.displayName !== 'Unknown User') {
                    userInfo = log.details.displayName;
                    if (log.details.email) {
                        userInfo += ` (${log.details.email})`;
                    }
                    if (log.details.userType) {
                        userInfo += ` - ${log.details.userType}`;
                    }
                } else if (log.details.email) {
                    userInfo = log.details.email;
                    if (log.details.userType) {
                        userInfo += ` - ${log.details.userType}`;
                    }
                }
            }

            // Add this to the event string if not already included
            if (!log.event.includes(userInfo)) {
                log.userDisplayInfo = userInfo;
            }

            return log;
        });

        // Apply client-side text search if needed
        if (filters.search) {
            const searchTerm = filters.search.toLowerCase();
            logs = logs.filter(log => {
                // Check basic fields
                if (log.event.toLowerCase().includes(searchTerm) ||
                    log.category.toLowerCase().includes(searchTerm) ||
                    log.source.toLowerCase().includes(searchTerm) ||
                    log.userId.toLowerCase().includes(searchTerm) ||
                    log.ipAddress.toLowerCase().includes(searchTerm)) {
                    return true;
                }

                // Search in details object if it exists
                if (log.details) {
                    // Convert details to string for searching
                    const detailsStr = JSON.stringify(log.details).toLowerCase();
                    if (detailsStr.includes(searchTerm)) {
                        return true;
                    }
                }

                return false;
            });
        }

        console.log('Filtered logs:', logs);
        return logs;
    } catch (error) {
        console.error('Error fetching logs:', error);
        return [];
    }
}

// Function to export logs to CSV
async function exportLogsToCSV(filters = {}) {
    try {
        // Fetch logs with the provided filters
        const logs = await fetchLogs({ ...filters, noLimit: true });

        if (logs.length === 0) {
            console.log('No logs to export');
            alert("No logs to export");
            return null;
        }

        // Define the fields to export
        const fields = ['timestamp', 'level', 'category', 'source', 'event', 'ipAddress', 'userId'];

        // Create CSV header row
        const header = fields.join(',') + '\n';

        // Create CSV content
        const csv = logs.reduce((acc, log) => {
            const values = fields.map(field => {
                const value = log[field] ? log[field].toString() : '';
                // Escape quotes and wrap in quotes
                return `"${value.replace(/"/g, '""')}"`;
            }).join(',');
            return acc + values + '\n';
        }, header);

        console.log('CSV data created successfully');

        // Create blob and download link
        const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
        const url = URL.createObjectURL(blob);
        const link = document.createElement('a');
        link.setAttribute('href', url);
        link.setAttribute('download', `system_logs_${new Date().toISOString().slice(0, 10)}.csv`);

        // Return the link for external clicking
        return link;
    } catch (error) {
        console.error('Error exporting logs to CSV:', error);
        alert('Failed to export logs: ' + error.message);
        return null;
    }
}

// Log authentication events
function setupAuthLogging() {
    if (!firebase.auth) {
        console.warn('Firebase Auth not available, skipping auth logging setup');
        return;
    }
    const auth = firebase.auth();

    console.log('Setting up auth logging...');

    // Track user login status to detect logouts
    let currentUserUID = null;

    // Log sign-in and sign-out events
    auth.onAuthStateChanged(async user => {
        try {
            console.log('Auth state changed:', user ? `User ${user.uid} signed in` : 'User signed out');

            // User signed in
            if (user) {
                // Store the current user ID to track for logout
                currentUserUID = user.uid;

                // Check if user is homeowner or skilled worker
                let userType = 'Unknown';
                try {
                    // Check if user is a skilled worker
                    const swDoc = await db.collection('skilled_workers').doc(user.uid).get();
                    if (swDoc.exists) {
                        userType = 'Skilled Worker';
                    } else {
                        // Check if user is a homeowner
                        const homeownerDoc = await db.collection('homeowners').doc(user.uid).get();
                        if (homeownerDoc.exists) {
                            userType = 'Homeowner';
                        }
                    }
                } catch (e) {
                    console.error('Error determining user type:', e);
                }

                // Log login event
                console.log('Logging user login event for:', user.email || user.uid);
                logActivity(
                    user.uid,
                    'User login successful',
                    'INFO',
                    'Authentication',
                    'Auth Service',
                    {
                        email: user.email || 'Unknown',
                        displayName: user.displayName || 'Unknown',
                        userType: userType
                    }
                );
            }
            // User signed out
            else if (currentUserUID) {
                // Log logout event
                console.log('Logging user logout event for ID:', currentUserUID);
                logActivity(
                    currentUserUID,
                    'User logout',
                    'INFO',
                    'Authentication',
                    'Auth Service',
                    { userId: currentUserUID }
                );

                // Reset current user after logging the logout
                currentUserUID = null;
            }
        } catch (error) {
            console.error('Error in auth state change logging:', error);
        }
    });

    // Note: auth.onError() is not available in Firebase Auth
    // Authentication errors are handled through try-catch blocks and onAuthStateChanged
    console.log('Auth logging setup complete - errors will be caught in try-catch blocks');
}

// Initialize auth logging
setupAuthLogging();