import { LightningElement, track, wire } from 'lwc';
import { NavigationMixin, CurrentPageReference } from 'lightning/navigation';
import { loadStyle } from 'lightning/platformResourceLoader';
import { getRecord, getFieldValue, updateRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { refreshApex } from '@salesforce/apex';
import USER_ID from '@salesforce/user/Id';
import NAME_FIELD from '@salesforce/schema/User.Name';
import PHOTO_FIELD from '@salesforce/schema/User.MediumPhotoUrl';
import FIRSTNAME_FIELD from '@salesforce/schema/User.FirstName';
import LASTNAME_FIELD from '@salesforce/schema/User.LastName';
import EMAIL_FIELD from '@salesforce/schema/User.Email';
import TITLE_FIELD from '@salesforce/schema/User.Title';
import PORTAL_GLOBAL_STYLES from '@salesforce/resourceUrl/portalGlobalStyles';
import INV_LOGO_PARTNER from '@salesforce/resourceUrl/inv_logo_partner_prtal';
import INV_LOGO_STICKY from '@salesforce/resourceUrl/inv_logo_sticky';
import PROFILE_USER_ICON from '@salesforce/resourceUrl/profileUserIcon';
import PROFILE_SIGNOUT_ICON from '@salesforce/resourceUrl/profileSignoutIcon';

import isGuest from '@salesforce/user/isGuest';
import communityBasePath from '@salesforce/community/basePath';
import getOpenCasesCount from '@salesforce/apex/PartnerPortalCaseController.getOpenCasesCount';
import getPendingFeedbackCase from '@salesforce/apex/PartnerPortalCaseController.getPendingFeedbackCase';
import uploadProfilePhoto from '@salesforce/apex/PartnerPortalController.uploadProfilePhoto';
import getNotifications from '@salesforce/apex/PartnerPortalController.getNotifications';
import markNotificationAsRead from '@salesforce/apex/PartnerPortalController.markNotificationAsRead';
import markAllNotificationsAsRead from '@salesforce/apex/PartnerPortalController.markAllNotificationsAsRead';
import searchPortal from '@salesforce/apex/PartnerPortalController.searchPortal';
import getArticleModuleName from '@salesforce/apex/PartnerPortalController.getArticleModuleName';
import getCustomerIdFromLicense from '@salesforce/apex/PartnerPortalController.getCustomerIdFromLicense';
import getCustomerIdFromServer from '@salesforce/apex/PartnerPortalController.getCustomerIdFromServer';
import getEndUserDashboardData from '@salesforce/apex/PartnerPortalDashboardController.getEndUserDashboardData';
import getEnabledModules from '@salesforce/apex/FeatureAccessService.getEnabledModules';
import checkSession from '@salesforce/apex/CustomLoginController.checkSession';

export default class DashboardHeader extends NavigationMixin(LightningElement) {
    @track activeTab = 'home';
    @track isLoginPage = false;
    @track isMfaPage = false;
    @track isEndUser = false;
    isGuestUser = isGuest;
    isSticky = false;

    @wire(getEndUserDashboardData)
    wiredEndUserData({ error, data }) {
        if (data) {
            this.isEndUser = data.isEndUser;
        } else if (error) {
            console.error('Error checking end user:', error);
        }
    }

    @track moduleAccessMap = {};

    @wire(getEnabledModules)
    wiredEnabledModules({ error, data }) {
        if (data) {
            this.moduleAccessMap = data;
        } else if (error) {
            console.error('Error fetching module access mapping:', error);
        }
    }
    userId = USER_ID;
    userName;
    userPhotoUrl;
    userFirstName = '';
    userLastName = '';
    userEmail = '';
    userTitle = 'Partner';
    @track openCasesCount = 3;

    @wire(getOpenCasesCount)
    wiredOpenCasesCount({ error, data }) {
        if (data !== undefined) {
            this.openCasesCount = data;
        } else if (error) {
            console.error('Error fetching open cases count:', error);
        }
    }

    @track notifications = [];
    @track showNotifications = false;
    @track showModal = false;
    @track selectedNotif = {};
    @track showProfileMenu = false;
    @track showProfileModal = false;
    @track firstNameVal = '';
    @track lastNameVal = '';
    @track emailVal = '';
    @track isSavingProfile = false;
    @track isUploadingPhoto = false;
    @track searchQuery = '';
    @track rawSearchResults = [];
    @track isSearching = false;
    @track showSearchResults = false;

    @track showFeedbackModal = false;
    @track pendingFeedbackCaseNumber = null;

    get showHome() {
        return this.moduleAccessMap && this.moduleAccessMap.home !== undefined ? this.moduleAccessMap.home : true;
    }

    get showCases() {
        return this.moduleAccessMap && this.moduleAccessMap.cases !== undefined ? this.moduleAccessMap.cases : true;
    }

    get showDevices() {
        return this.moduleAccessMap && this.moduleAccessMap.devices !== undefined ? this.moduleAccessMap.devices : true;
    }

    get showKnowledge() {
        return this.moduleAccessMap && this.moduleAccessMap.knowledge !== undefined ? this.moduleAccessMap.knowledge : true;
    }

    get showReports() {
        return this.moduleAccessMap && this.moduleAccessMap.reports !== undefined ? this.moduleAccessMap.reports : true;
    }

    get showLicenses() {
        return this.moduleAccessMap && this.moduleAccessMap.licenses !== undefined ? this.moduleAccessMap.licenses : true;
    }

    get showOpenCasesCount() {
        return Number(this.openCasesCount) > 0;
    }

    // Empty space

    _wiredUserData;
    @wire(getRecord, { recordId: '$userId', fields: [NAME_FIELD, PHOTO_FIELD, FIRSTNAME_FIELD, LASTNAME_FIELD, EMAIL_FIELD, TITLE_FIELD] })
    userData(value) {
        this._wiredUserData = value;
        const { error, data } = value;
        if (data) {
            this.userName = getFieldValue(data, NAME_FIELD);
            this.userPhotoUrl = getFieldValue(data, PHOTO_FIELD);
            this.userFirstName = getFieldValue(data, FIRSTNAME_FIELD) || '';
            this.userLastName = getFieldValue(data, LASTNAME_FIELD) || '';
            this.userEmail = getFieldValue(data, EMAIL_FIELD) || '';
            this.userTitle = getFieldValue(data, TITLE_FIELD) || 'Partner';
        } else if (error) {
            console.error('Error fetching user data:', error);
        }
    }

    get userInitials() {
        return this.userFirstInitial;
    }

    get userFirstInitial() {
        if (this.userFirstName) {
            return this.userFirstName.charAt(0).toUpperCase();
        }
        if (this.userName) {
            return this.userName.charAt(0).toUpperCase();
        }
        return '?';
    }

    get showUserPhoto() {
        if (!this.userPhotoUrl) {
            return false;
        }
        const urlStr = this.userPhotoUrl.toLowerCase();
        if (urlStr.includes('/profilephoto/005/m') || 
            urlStr.includes('/profilephoto/005/f') || 
            urlStr.includes('/profilephoto/005/t') ||
            urlStr.includes('default_profile') ||
            urlStr.includes('/services/images/photo/005') ||
            urlStr.includes('/services/images/photo/default') ||
            urlStr.endsWith('/005/m') ||
            urlStr.endsWith('/005/f') ||
            urlStr.endsWith('/005/t')) {
            return false;
        }
        return true;
    }

    toggleProfileMenu() {
        this.showProfileMenu = !this.showProfileMenu;
        if (this.showProfileMenu) this.showNotifications = false;
    }

    closeProfileMenu() {
        this.showProfileMenu = false;
    }

    openProfileModal() {
        this.firstNameVal = this.userFirstName;
        this.lastNameVal = this.userLastName;
        this.emailVal = this.userEmail;
        this.showProfileModal = true;
        this.showProfileMenu = false;
    }

    closeProfileModal() {
        this.showProfileModal = false;
    }

    handleFirstNameChange(event) {
        this.firstNameVal = event.target.value;
    }

    handleLastNameChange(event) {
        this.lastNameVal = event.target.value;
    }

    handleEmailChange(event) {
        this.emailVal = event.target.value;
    }

    triggerPhotoUpload() {
        const fileInput = this.template.querySelector('input[type="file"]');
        if (fileInput) {
            fileInput.click();
        }
    }

    handleFileChange(event) {
        const file = event.target.files[0];
        if (!file) return;

        if (file.size > 2 * 1024 * 1024) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'File Too Large',
                message: 'Profile image size must be under 2MB.',
                variant: 'error'
            }));
            return;
        }

        this.isUploadingPhoto = true;
        this.isSavingProfile = true;

        const reader = new FileReader();
        reader.onloadend = () => {
            const base64Data = reader.result.split(',')[1];
            uploadProfilePhoto({
                base64Data: base64Data,
                fileName: file.name,
                contentType: file.type
            })
            .then(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Profile picture updated successfully.',
                    variant: 'success'
                }));
                this.isUploadingPhoto = false;
                this.isSavingProfile = false;
                event.target.value = '';
                if (this._wiredUserData) {
                    return refreshApex(this._wiredUserData);
                }
            })
            .catch(error => {
                console.error('Error uploading photo:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error updating profile picture',
                    message: error.body ? error.body.message : 'Unknown error',
                    variant: 'error'
                }));
                this.isUploadingPhoto = false;
                this.isSavingProfile = false;
                event.target.value = '';
            });
        };
        reader.readAsDataURL(file);
    }

    handleUpdateProfile() {
        if (!this.firstNameVal.trim() || !this.lastNameVal.trim() || !this.emailVal.trim()) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'All fields are required.',
                variant: 'error'
            }));
            return;
        }

        this.isSavingProfile = true;
        
        const fields = {};
        fields['Id'] = this.userId;
        fields[FIRSTNAME_FIELD.fieldApiName] = this.firstNameVal.trim();
        fields[LASTNAME_FIELD.fieldApiName] = this.lastNameVal.trim();
        fields[EMAIL_FIELD.fieldApiName] = this.emailVal.trim();

        const recordInput = { fields };

        updateRecord(recordInput)
            .then(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Success',
                    message: 'Profile updated successfully.',
                    variant: 'success'
                }));
                this.showProfileModal = false;
                this.isSavingProfile = false;
            })
            .catch(error => {
                console.error('Error updating profile:', error);
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Error updating profile',
                    message: error.body ? error.body.message : 'Unknown error',
                    variant: 'error'
                }));
                this.isSavingProfile = false;
            });
    }

    handleLogout() {
        sessionStorage.clear();
        const basePath = communityBasePath ? communityBasePath.replace(/\/$/, '') : ' ';
        const logoutUrl = `${basePath}/secur/logout.jsp?retUrl=${encodeURIComponent('/login')}`;
        window.location.replace(logoutUrl);
    }

    get hasNotifications() {
        return this.notifications && this.notifications.length > 0;
    }

    get unreadCount() {
        return this.notifications.filter(n => n.unread).length;
    }

    get unreadCountText() {
        const count = this.unreadCount;
        return count > 0 ? `${count} unread` : 'No unread notifications';
    }

    // Limit dropdown to first 4 entries
    get formattedNotifications() {
        return this.notifications.slice(0, 4).map(n => {
            let badgeClass = 'badge-low';
            let accentClass = 'priority-low';
            if (n.priority === 'high') {
                badgeClass = 'badge-high';
                accentClass = 'priority-high';
            } else if (n.priority === 'medium') {
                badgeClass = 'badge-medium';
                accentClass = 'priority-medium';
            }
            return {
                ...n,
                itemClass: n.unread ? `notif-item unread ${accentClass}` : `notif-item ${accentClass}`,
                badgeClass: `priority-badge slds-m-left_small ${badgeClass}`
            };
        });
    }

    // Load notifications from Salesforce database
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

    handleNotifClick(event) {
        const id = event.currentTarget.dataset.id;
        const notif = this.notifications.find(n => n.id === id);
        if (notif) {
            this.selectedNotif = notif;
            this.showModal = true;
            this.showNotifications = false; // close dropdown

            if (notif.unread) {
                this.markAsRead(notif.id);
            }
        }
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

    markAllAsRead() {
        this.notifications = this.notifications.map(n => ({ ...n, unread: false }));
        markAllNotificationsAsRead()
            .catch(error => {
                console.error('Error marking all as read:', error);
            });
    }

    toggleNotifications() {
        this.showNotifications = !this.showNotifications;
        if (this.showNotifications) {
            this.showProfileMenu = false;
            this.loadNotifications(); // Reload to sync any reads from detail page
        }
    }

    closeNotifications() {
        this.showNotifications = false;
    }

    navigateToAllNotifications() {
        this.showNotifications = false;
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'notificationsManagement__c'
            }
        });
    }

    // Modal helpers (Image 2)
    closeModal() {
        this.showModal = false;
        this.selectedNotif = {};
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
        this.showNotifications = false;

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

    @wire(CurrentPageReference)
    handlePageReference(pageRef) {
        if (pageRef && pageRef.attributes) {
            const pageName = pageRef.attributes.name || '';
            const lowerPageName = pageName.toLowerCase();

            this.isLoginPage = (lowerPageName === 'login' || lowerPageName.includes('login'));
            this.isMfaPage = (lowerPageName.includes('mfa') || lowerPageName.includes('custom-mfa'));

            if (lowerPageName.includes('case')) {
                this.activeTab = 'cases';
            } else if (lowerPageName.includes('device') || lowerPageName.includes('server')) {
                this.activeTab = 'devices';
            } else if (lowerPageName.includes('knowledge') || lowerPageName.includes('faq') || lowerPageName.includes('article')) {
                this.activeTab = 'knowledge';
            } else if (lowerPageName.includes('report')) {
                this.activeTab = 'reports';
            } else if (lowerPageName.includes('renewal') || lowerPageName.includes('asc') || lowerPageName.includes('license')) {
                this.activeTab = 'licenses';
            } else if (lowerPageName === 'home') {
                this.activeTab = 'home';
            }

            if (pageRef.state && pageRef.state.term) {
                this.searchQuery = pageRef.state.term;
            } else if (pageRef.state && pageRef.state.searchKey) {
                this.searchQuery = pageRef.state.searchKey;
            }
        }
    }

    connectedCallback() {
        try {
            let link = document.querySelector("link[rel*='icon']") || document.createElement('link');
            link.type = 'image/png';
            link.rel = 'shortcut icon';
            link.href = 'https://www.invixium.com/wp-content/themes/invixium/assets/images/fevicon.png';
            document.head.appendChild(link);
        } catch (e) {
            console.warn('Could not set favicon', e);
        }

        try {
            loadStyle(this, PORTAL_GLOBAL_STYLES);
        } catch(e) { console.warn(e); }
        
        const currentPath = (window.location && window.location.pathname) ? window.location.pathname.toLowerCase() : '';
        const isOnMfaPage = currentPath.includes('/custom-mfa');
        const isOnLoginPage = currentPath.includes('/login');
        
        if (!this.isGuestUser && !this.checkIsBuilder && !isOnMfaPage && !isOnLoginPage) {
            this._checkSessionOnReturn();
            this.loadNotifications();
            this.checkPendingFeedback();

            // Listen for refresh notifications event from sibling components
            this._refreshNotifsHandler = () => {
                this.loadNotifications();
            };
            document.addEventListener('refreshnotifications', this._refreshNotifsHandler);

            // Periodically poll for updates (e.g. every 8 seconds) as backup or for external events
            this.pollingInterval = setInterval(() => {
                this.loadNotifications();
            }, 8000);

            // When user returns to the tab, verify the session is still alive
            this._visibilityHandler = () => {
                if (document.visibilityState === 'visible') {
                    this._checkSessionOnReturn();
                }
            };
            document.addEventListener('visibilitychange', this._visibilityHandler);
        }

        try {
            this._scrollHandler = this.handleScroll.bind(this);
            window.addEventListener('scroll', this._scrollHandler);
        } catch(e) { console.warn(e); }

        try {
            const path = (window.location && window.location.pathname) ? window.location.pathname.toLowerCase() : '';
            if (path.includes('/login')) {
                this.isLoginPage = true;
            }
            if (path.includes('/custom-mfa')) {
                this.isMfaPage = true;
            }

            if (path.includes('/case')) {
                this.activeTab = 'cases';
            } else if (path.includes('/device') || path.includes('/customer') || path.includes('/server')) {
                this.activeTab = 'devices';
            } else if (path.includes('/knowledge')) {
                this.activeTab = 'knowledge';
            } else if (path.includes('/report')) {
                this.activeTab = 'reports';
            } else if (path.includes('/notification')) {
                this.activeTab = 'notifications';
            } else {
                this.activeTab = 'home';
            }
        } catch (e) {
            console.warn('Routing path error caught:', e);
        }
    }

    disconnectedCallback() {
        if (this._scrollHandler) {
            window.removeEventListener('scroll', this._scrollHandler);
        }
        if (this._refreshNotifsHandler) {
            document.removeEventListener('refreshnotifications', this._refreshNotifsHandler);
        }
        if (this.pollingInterval) {
            clearInterval(this.pollingInterval);
        }
        if (this._visibilityHandler) {
            document.removeEventListener('visibilitychange', this._visibilityHandler);
        }
    }

    handleScroll() {
        const scrollValue = window.scrollY;
        const threshold = 90;
        
        this.isSticky = scrollValue > threshold;
        
        const primaryLogo = this.template.querySelector('.logo-primary');
        if (primaryLogo) {
            // Keep the logo visually attached to the page by translating it up exactly as much as the scroll
            const translateVal = Math.min(scrollValue, threshold);
            primaryLogo.style.transform = `translateY(-${translateVal}px)`;
        }
    }

    get partnerLogoUrl() {
        return INV_LOGO_PARTNER;
    }

    get stickyLogoUrl() {
        return INV_LOGO_STICKY;
    }

    get profileUserIcon() {
        return PROFILE_USER_ICON;
    }

    get profileSignoutIcon() {
        return PROFILE_SIGNOUT_ICON;
    }

    get logoContainerClass() {
        return this.isSticky ? 'logo-container logo-sticky slds-m-right_xx-large' : 'logo-container slds-m-right_xx-large';
    }

    get primaryLogoClass() {
        return this.isSticky ? 'logo-primary hidden' : 'logo-primary';
    }

    get secondaryLogoClass() {
        return this.isSticky ? 'logo-secondary visible' : 'logo-secondary';
    }

    get homeClass() { return this.activeTab === 'home' ? 'nav-item active' : 'nav-item'; }
    get casesClass() { return this.activeTab === 'cases' ? 'nav-item active' : 'nav-item'; }
    get devicesClass() { return this.activeTab === 'devices' ? 'nav-item active' : 'nav-item'; }
    get knowledgeClass() { return this.activeTab === 'knowledge' ? 'nav-item active' : 'nav-item'; }
    get reportsClass() { return this.activeTab === 'reports' ? 'nav-item active' : 'nav-item'; }
    get licensesClass() { return this.activeTab === 'licenses' ? 'nav-item active' : 'nav-item'; }

    handleLicensesClick(event) {
        event.preventDefault();
        this.activeTab = 'licenses';
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'License_History__c'
            }
        });
    }

    handleCasesClick(event) {
        event.preventDefault();
        this.activeTab = 'cases';
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Case_Management__c'
            }
        });
    }

    handleKnowledgeClick(event) {
        event.preventDefault();
        this.activeTab = 'knowledge';
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Knowledge_Management__c'
            }
        });
    }

    handleDevicesClick(event) {
        event.preventDefault();
        this.activeTab = 'devices';
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Device_Management__c'
            }
        });
    }

    handleHomeClick(event) {
        event.preventDefault();
        this.activeTab = 'home';
      
            this[NavigationMixin.Navigate]({
                type: 'comm__namedPage',
                attributes: {
                    name: 'Home'
                }
            });     
    }
    
    handleLoginClick() {
        this[NavigationMixin.Navigate]({
            type: 'comm__loginPage',
            attributes: {
                actionName: 'login'
            }
        });
    }

    handleReportsClick(event) {
        event.preventDefault();
        this.activeTab = 'reports';
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: 'Reports_Management__c'
            }
        });
    }

    get showHeader() {
        return !this.isLoginPage && !this.isMfaPage;
    }

    handleLogoError(event) {
        console.warn('Dashboard logo failed to load');
    }

    get hasSearchResults() {
        return this.rawSearchResults && this.rawSearchResults.length > 0;
    }

    get searchResults() {
        if (!this.rawSearchResults) return [];
        return this.rawSearchResults.map(res => {
            let iconName = 'standard:empty';
            let iconClass = 'result-icon-container';
            if (res.type === 'Case') {
                iconName = 'standard:case';
                iconClass += ' icon-case';
            } else if (res.type === 'Customer') {
                iconName = 'standard:account';
                iconClass += ' icon-customer';
            } else if (res.type === 'Device' || res.type === 'Server') {
                iconName = 'standard:asset_relationship';
                iconClass += ' icon-device';
            } else if (res.type === 'Knowledge') {
                iconName = 'standard:knowledge';
                iconClass += ' icon-knowledge';
            } else if (res.type === 'License') {
                iconName = 'standard:contract';
                iconClass += ' icon-license';
            }
            return {
                ...res,
                iconName,
                iconClass
            };
        });
    }

    searchTimeout;

    handleSearch(event) {
        this.searchQuery = event.target.value;
        
        if (!this.searchQuery || this.searchQuery.trim().length < 2) {
            this.rawSearchResults = [];
            this.showSearchResults = false;
            return;
        }

        this.showSearchResults = true;
        this.isSearching = true;

        clearTimeout(this.searchTimeout);
        this.searchTimeout = setTimeout(() => {
            searchPortal({ searchTerm: this.searchQuery })
                .then(result => {
                    this.rawSearchResults = result;
                    this.isSearching = false;
                })
                .catch(error => {
                    console.error('Error during global search:', error);
                    this.isSearching = false;
                });
        }, 300);
    }

    handleFocus() {
        if (this.searchQuery && this.searchQuery.trim().length >= 2) {
            this.showSearchResults = true;
        }
    }

    handleBlur() {
        // Delay closing so that click events on dropdown items have time to trigger
        setTimeout(() => {
            this.showSearchResults = false;
        }, 250);
    }

    clearSearch() {
        this.searchQuery = '';
        this.rawSearchResults = [];
        this.showSearchResults = false;
    }

    handleResultClick(event) {
        const id = event.currentTarget.dataset.id;
        const type = event.currentTarget.dataset.type;
        const customerId = event.currentTarget.dataset.customerId || '';
        
        this.showSearchResults = false;
        this.searchQuery = '';
        
        let pageName = 'Home';
        let statePayload = {};
        
        if (type === 'Case') {
            pageName = 'Case_Detail__c';
            statePayload = { c__caseId: id };
        } else if (type === 'Customer') {
            pageName = 'Customer_Detail__c';
            statePayload = { id: id };
        } else if (type === 'Server' || type === 'Device') {
            if (customerId) {
                pageName = 'Customer_Detail__c';
                statePayload = { id: customerId, c__tab: 'servers' };
            } else {
                // Fallback: look up customerId from the cached search results
                const resultItem = this.rawSearchResults.find(r => r.id === id);
                if (resultItem && resultItem.customerId) {
                    pageName = 'Customer_Detail__c';
                    statePayload = { id: resultItem.customerId, c__tab: 'servers' };
                } else {
                    console.warn('Server/Device result has no associated customer account:', id);
                    pageName = 'Customer_Management__c';
                }
            }
        } else if (type === 'Knowledge') {
            const kbItem = this.rawSearchResults.find(k => k.id === id);
            pageName = 'Knowledge_Management__c';
            statePayload = { c__tab: kbItem && kbItem.secondaryInfo ? kbItem.secondaryInfo : 'policies' };
        } else if (type === 'License') {
            pageName = 'License_History__c';
        }
        
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: pageName
            },
            state: statePayload
        });
    }

    checkPendingFeedback() {
        if (sessionStorage.getItem('feedbackModalDismissed') === 'true') {
            return;
        }
        
        getPendingFeedbackCase()
            .then(caseNumber => {
                if (caseNumber) {
                    this.pendingFeedbackCaseNumber = caseNumber;
                    this.showFeedbackModal = true;
                    // Use document-level event so sibling components (e.g. invixiumDashboard) can hear it
                    document.dispatchEvent(new CustomEvent('showfeedbackmodal', {
                        detail: { caseNumber: caseNumber }
                    }));
                }
            })
            .catch(error => {
                console.error('Error checking pending feedback:', error);
            });
    }

    handleFeedbackClose() {
        sessionStorage.setItem('feedbackModalDismissed', 'true');
        this.showFeedbackModal = false;
        this.pendingFeedbackCaseNumber = null;
    }

    // ── Session Check on Tab Return ──────────────────────────────────────

    /**
     * Called whenever the user makes the browser tab visible again.
     * Asks Apex if the Salesforce session is still alive.
     * If it is not (or any error occurs), the user is immediately
     * redirected to the community login page.
     */
    get checkIsBuilder() {
        return window.location.hostname.includes('live-preview') || 
               window.location.hostname.includes('commeditor') ||
               window.location.href.includes('commeditor');
    }

    _checkSessionOnReturn() {
        const currentPath = window.location.pathname.toLowerCase();
        if (currentPath.includes('/login') || currentPath.includes('/custom-mfa')) {
            return;
        }
        checkSession()
            .then(status => {
                const basePath = communityBasePath ? communityBasePath.replace(/\/$/, '') : '';
                const currentUrl = window.location.pathname + window.location.search;
                if (status === 'VERIFIED') {
                    sessionStorage.setItem('mfa_verified', 'true');
                } else if (status === 'GUEST') {
                    window.location.replace(`${basePath}/login?startURL=${encodeURIComponent(currentUrl)}`);
                } else if (status === 'MFA_REQUIRED') {
                    if (sessionStorage.getItem('mfa_verified') === 'true') {
                        window.location.replace(`${basePath}/login?startURL=${encodeURIComponent(currentUrl)}`);
                    } else {
                        // Redirect to the custom 2FA page and pass the current page URL as startURL
                        window.location.replace(`${basePath}/custom-mfa?startURL=${encodeURIComponent(currentUrl)}`);
                    }
                }
            })
            .catch(() => {
                const basePath = communityBasePath ? communityBasePath.replace(/\/$/, '') : '';
                const currentUrl = window.location.pathname + window.location.search;
                window.location.replace(`${basePath}/login?startURL=${encodeURIComponent(currentUrl)}`);
            });
    }
}