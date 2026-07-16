import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import getNotifications from '@salesforce/apex/PartnerPortalController.getNotifications';
import markNotificationAsRead from '@salesforce/apex/PartnerPortalController.markNotificationAsRead';
import markAllNotificationsAsRead from '@salesforce/apex/PartnerPortalController.markAllNotificationsAsRead';
import getArticleModuleName from '@salesforce/apex/PartnerPortalController.getArticleModuleName';
import getCustomerIdFromLicense from '@salesforce/apex/PartnerPortalController.getCustomerIdFromLicense';
import getCustomerIdFromServer from '@salesforce/apex/PartnerPortalController.getCustomerIdFromServer';
import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';

export default class NotificationsManagement extends NavigationMixin(LightningElement) {
    @track searchKey = '';
    @track currentFilter = 'all';
    @track notifications = [];
    @track showModal = false;
    @track selectedNotif = {};
    @track isEndUser = false;

    @wire(getEndUserDashboardData)
    wiredEndUserData({ error, data }) {
        if (data) {
            this.isEndUser = data.isEndUser;
        } else if (error) {
            console.error('Error checking end user:', error);
        }
    }

    connectedCallback() {
        this.loadNotifications();
    }

    loadNotifications() {
        getNotifications()
            .then(result => {
                this.notifications = result.map(n => ({
                    id: n.Id,
                    title: n.Title__c,
                    body: n.Body__c,
                    priority: n.Priority__c ? n.Priority__c.toLowerCase() : 'low',
                    unread: !n.Is_Read__c,
                    type: n.Type__c,
                    targetId: n.Target_Record_Id__c,
                    time: this.formatRelativeTime(n.CreatedDate)
                }));
            })
            .catch(error => {
                console.error('Error loading notifications:', error);
            });
    }

    formatRelativeTime(createdDateVal) {
        if (!createdDateVal) return '';
        try {
            const created = new Date(createdDateVal);
            const now = new Date();
            const diffMs = now.getTime() - created.getTime();
            const diffMins = Math.floor(diffMs / 60000);
            
            if (diffMins < 1) return 'Just now';
            if (diffMins < 60) return `${diffMins} mins ago`;
            
            const diffHours = Math.floor(diffMins / 60);
            if (diffHours < 24) return `${diffHours} hours ago`;
            
            const diffDays = Math.floor(diffHours / 24);
            if (diffDays === 1) return 'Yesterday';
            if (diffDays < 7) return `${diffDays} days ago`;
            
            return created.toLocaleDateString();
        } catch (e) {
            return '';
        }
    }

    // Counters
    get allCount() {
        return this.notifications.length;
    }

    get unreadCount() {
        return this.notifications.filter(n => n.unread).length;
    }

    get highCount() {
        return this.notifications.filter(n => n.priority === 'high').length;
    }

    // Filter UI active classes
    get allFilterClass() {
        return this.currentFilter === 'all' ? 'filter-btn active' : 'filter-btn';
    }

    get unreadFilterClass() {
        return this.currentFilter === 'unread' ? 'filter-btn active' : 'filter-btn';
    }

    get highFilterClass() {
        return this.currentFilter === 'high' ? 'filter-btn active' : 'filter-btn';
    }

    get hasNotifications() {
        return this.filteredNotifications.length > 0;
    }

    // List of notifications filtered & mapped with layout classes
    get filteredNotifications() {
        let list = [...this.notifications];

        // Search key filter
        if (this.searchKey) {
            const key = this.searchKey.toLowerCase();
            list = list.filter(n => 
                n.title.toLowerCase().includes(key) ||
                n.body.toLowerCase().includes(key) ||
                n.type.toLowerCase().includes(key)
            );
        }

        // Tab filter
        if (this.currentFilter === 'unread') {
            list = list.filter(n => n.unread);
        } else if (this.currentFilter === 'high') {
            list = list.filter(n => n.priority === 'high');
        }

        // Add display classes
        return list.map(n => {
            let badgeClass = 'priority-badge badge-low';
            let accentClass = 'priority-low';
            if (n.priority === 'high') {
                badgeClass = 'priority-badge badge-high';
                accentClass = 'priority-high';
            } else if (n.priority === 'medium') {
                badgeClass = 'priority-badge badge-medium';
                accentClass = 'priority-medium';
            }

            return {
                ...n,
                itemClass: n.unread ? `notif-card-item unread-card ${accentClass}` : `notif-card-item ${accentClass}`,
                badgeClass: badgeClass
            };
        });
    }

    // Event Handlers
    handleSearchChange(event) {
        this.searchKey = event.target.value;
    }

    handleFilterSelect(event) {
        this.currentFilter = event.currentTarget.dataset.filter;
    }

    handleNotifClick(event) {
        const id = event.currentTarget.dataset.id;
        const notif = this.notifications.find(n => n.id === id);
        if (notif) {
            this.selectedNotif = notif;
            this.showModal = true;
            
            if (notif.unread) {
                this.markAsRead(notif.id);
            }
        }
    }

    handleMarkAllRead() {
        this.notifications = this.notifications.map(n => ({ ...n, unread: false }));
        markAllNotificationsAsRead()
            .catch(error => {
                console.error('Error marking all as read:', error);
            });
    }

    // Modal Operations
    closeModal() {
        this.showModal = false;
        this.selectedNotif = {};
    }

    markAsRead(id) {
        this.notifications = this.notifications.map(n => {
            if (n.id === id) {
                return { ...n, unread: false };
            }
            return n;
        });
        this.selectedNotif = { ...this.selectedNotif, unread: false };
        markNotificationAsRead({ notifId: id })
            .catch(error => {
                console.error('Error marking notification as read:', error);
            });
    }

    markSelectedAsRead() {
        if (this.selectedNotif && this.selectedNotif.id) {
            this.markAsRead(this.selectedNotif.id);
        }
    }

    get isHighPriority() {
        return this.selectedNotif.priority === 'high';
    }

    get modalPriorityBadgeClass() {
        if (this.selectedNotif.priority === 'high') return 'priority-badge-modal modal-high';
        if (this.selectedNotif.priority === 'medium') return 'priority-badge-modal modal-medium';
        return 'priority-badge-modal modal-low';
    }

    get priorityLabel() {
        if (this.selectedNotif.priority) {
            return this.selectedNotif.priority.charAt(0).toUpperCase() + this.selectedNotif.priority.slice(1);
        }
        return '';
    }

    get readStatusLabel() {
        return this.selectedNotif.unread ? 'Unread' : 'Read';
    }

    get redirectButtonLabel() {
        const type = this.selectedNotif.type || '';
        const typeLower = type.toLowerCase();
        const title = this.selectedNotif.title || '';
        const titleLower = title.toLowerCase();
        if (typeLower === 'license') return 'View License Details';
        if (typeLower === 'case') return 'View Case Details';
        if (typeLower === 'asc') return 'View Renewal Details';
        if (typeLower === 'server') return 'View Server Details';
        if (typeLower === 'device') return 'View Device Details';
        if (typeLower === 'customer' || (typeLower === 'general' && titleLower === 'new customer created')) return 'View Customer Details';
        return 'View Details';
    }

    handleRedirect() {
        const type = this.selectedNotif.type || '';
        const typeLower = type.toLowerCase();
        const title = this.selectedNotif.title || '';
        const titleLower = title.toLowerCase();
        this.showModal = false;

        let pageName = 'Home';
        let statePayload = {};
        const targetId = this.selectedNotif.targetId;

        if (typeLower === 'license') {
            if (this.isEndUser) {
                this[NavigationMixin.Navigate]({
                    type: 'comm__namedPage',
                    attributes: {
                        name: 'License_History__c'
                    }
                });
            } else {
                if (targetId) {
                    getCustomerIdFromLicense({ licenseId: targetId })
                        .then(customerId => {
                            if (customerId) {
                                this[NavigationMixin.Navigate]({
                                    type: 'comm__namedPage',
                                    attributes: {
                                        name: 'Customer_Detail__c'
                                    },
                                    state: {
                                        id: customerId,
                                        c__tab: 'licenses'
                                    }
                                });
                            } else {
                                this[NavigationMixin.Navigate]({
                                    type: 'comm__namedPage',
                                    attributes: {
                                        name: 'Customer_Management__c'
                                    }
                                });
                            }
                        })
                        .catch(error => {
                            console.error('Error fetching customer ID:', error);
                            this[NavigationMixin.Navigate]({
                                type: 'comm__namedPage',
                                attributes: {
                                    name: 'Customer_Management__c'
                                }
                            });
                        });
                } else {
                    this[NavigationMixin.Navigate]({
                        type: 'comm__namedPage',
                        attributes: {
                            name: 'Customer_Management__c'
                        }
                    });
                }
            }
            return;
        } else if (typeLower === 'customer' || (typeLower === 'general' && titleLower === 'new customer created')) {
            if (targetId) {
                pageName = 'Customer_Detail__c';
                statePayload = { id: targetId };
            } else {
                pageName = 'Customer_Management__c';
            }
        } else if (typeLower === 'server') {
            if (targetId) {
                getCustomerIdFromServer({ serverId: targetId })
                    .then(customerId => {
                        if (customerId) {
                            this[NavigationMixin.Navigate]({
                                type: 'comm__namedPage',
                                attributes: {
                                    name: 'Customer_Detail__c'
                                },
                                state: {
                                    id: customerId,
                                    c__tab: 'servers'
                                }
                            });
                        } else {
                            this[NavigationMixin.Navigate]({
                                type: 'comm__namedPage',
                                attributes: {
                                    name: 'Device_Management__c'
                                }
                            });
                        }
                    })
                    .catch(error => {
                        console.error('Error fetching customer ID for server:', error);
                        this[NavigationMixin.Navigate]({
                            type: 'comm__namedPage',
                            attributes: {
                                name: 'Device_Management__c'
                            }
                        });
                    });
            } else {
                this[NavigationMixin.Navigate]({
                    type: 'comm__namedPage',
                    attributes: {
                        name: 'Device_Management__c'
                    }
                });
            }
            return;
        } else if (typeLower === 'device') {
            pageName = 'Device_Management__c';
        } else if (typeLower === 'asc') {
            pageName = 'ASC_Renewals__c';
        } else if (typeLower === 'case') {
            if (targetId) {
                pageName = 'Case_Detail__c';
                statePayload = { c__caseId: targetId };
            } else {
                pageName = 'Case_Management__c';
            }
        } else if (typeLower === 'documentation') {
            pageName = 'Knowledge_Management__c';
            if (targetId) {
                getArticleModuleName({ articleId: targetId })
                    .then(moduleName => {
                        this[NavigationMixin.Navigate]({
                            type: 'comm__namedPage',
                            attributes: {
                                name: 'Knowledge_Management__c'
                            },
                            state: {
                                c__tab: moduleName || 'policies'
                            }
                        });
                    })
                    .catch(() => {
                        this[NavigationMixin.Navigate]({
                            type: 'comm__namedPage',
                            attributes: {
                                name: 'Knowledge_Management__c'
                            }
                        });
                    });
                return;
            }
        }

        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: pageName
            },
            state: statePayload
        });
    }
}