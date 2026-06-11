import { LightningElement, track } from 'lwc';
import getWorkspaceData from '@salesforce/apex/CMSModuleController.getWorkspaceData';

// Static resources for custom module icons in preview
import kbFeatureIcon from '@salesforce/resourceUrl/kb_feature_icon';
import kbVideoIcon from '@salesforce/resourceUrl/kb_video_icon';
import kbFaqIcon from '@salesforce/resourceUrl/kb_faq_icon';
import kbDownloadIcon from '@salesforce/resourceUrl/kb_download_icon';
import kbPolicyIcon from '@salesforce/resourceUrl/kb_policy_icon';
import kbManualIcon from '@salesforce/resourceUrl/kb_manual_icon';

export default class KnowledgeAdminConsole extends LightningElement {
    @track modules = [];
    @track categories = [];
    @track articles = [];
    @track updates = [];
    
    @track isLoading = true;
    @track isPreviewMode = false;
    @track selectedSidebar = 'modules'; // default selection
    
    // Portal preview active tab states
    @track previewActiveTab = '';
    
    // Global search query
    @track globalSearchQuery = '';

    connectedCallback() {
        this.loadWorkspaceData();
    }

    loadWorkspaceData() {
        this.isLoading = true;
        getWorkspaceData()
            .then(result => {
                this.modules = result.modules || [];
                this.categories = result.categories || [];
                this.articles = result.articles || [];
                this.updates = result.updates || [];
                
                // If a module was selected previously and no longer exists, reset selection
                if (this.selectedSidebar !== 'modules' && this.selectedSidebar !== 'updates') {
                    const exists = this.modules.some(m => m.Id === this.selectedSidebar);
                    if (!exists) {
                        this.selectedSidebar = 'modules';
                    }
                }
                
                // Set default preview active tab
                const activeModules = this.modules.filter(m => m.Active__c);
                if (activeModules.length > 0 && !this.previewActiveTab) {
                    this.previewActiveTab = activeModules[0].API_Name__c;
                }
                this.isLoading = false;
            })
            .catch(error => {
                console.error('Error loading workspace data:', error);
                this.isLoading = false;
            });
    }

    refreshWorkspaceData() {
        this.loadWorkspaceData();
    }

    // Sidebar Navigation Computations
    get sidebarModules() {
        return this.modules.map(mod => ({
            ...mod,
            navClass: this.selectedSidebar === mod.Id ? 'nav-item active-nav' : 'nav-item'
        }));
    }

    get modulesSidebarClass() {
        return this.selectedSidebar === 'modules' ? 'nav-item active-nav' : 'nav-item';
    }

    get updatesSidebarClass() {
        return this.selectedSidebar === 'updates' ? 'nav-item active-nav' : 'nav-item';
    }

    get isNavModules() {
        return this.selectedSidebar === 'modules';
    }

    get isNavUpdates() {
        return this.selectedSidebar === 'updates';
    }

    get isNavModuleWorkspace() {
        return this.selectedSidebar !== 'modules' && this.selectedSidebar !== 'updates';
    }

    get activeModule() {
        return this.modules.find(m => m.Id === this.selectedSidebar) || {};
    }

    // Event Handlers for Sidebar Navigation
    handleSidebarSelect(event) {
        this.selectedSidebar = event.currentTarget.dataset.nav;
        this.globalSearchQuery = ''; // clear search when navigating
    }

    // Portal Preview Layout Computations
    get previewModulesList() {
        const activeModules = this.modules.filter(mod => mod.Active__c);
        return activeModules.map(mod => {
            const isActive = this.previewActiveTab === mod.API_Name__c;
            const themeClass = mod.Theme_Color__c ? `theme-${mod.Theme_Color__c}` : '';
            
            let customIconUrl = '';
            let isCustomIcon = false;

            if (mod.API_Name__c === 'feature-descriptions') {
                customIconUrl = kbFeatureIcon;
                isCustomIcon = true;
            } else if (mod.API_Name__c === 'videos') {
                customIconUrl = kbVideoIcon;
                isCustomIcon = true;
            } else if (mod.API_Name__c === 'faqs') {
                customIconUrl = kbFaqIcon;
                isCustomIcon = true;
            } else if (mod.API_Name__c === 'downloads') {
                customIconUrl = kbDownloadIcon;
                isCustomIcon = true;
            } else if (mod.API_Name__c === 'policies') {
                customIconUrl = kbPolicyIcon;
                isCustomIcon = true;
            } else if (mod.API_Name__c === 'user-manual') {
                customIconUrl = kbManualIcon;
                isCustomIcon = true;
            }

            return {
                ...mod,
                cardClass: isActive ? `tab-card active-card ${themeClass}` : `tab-card ${themeClass}`,
                iconCircleClass: `icon-circle ${mod.Icon_Color__c || 'icon-orange'}`,
                iconClass: `category-icon-svg ${mod.Icon_Color__c || 'icon-orange'}`,
                isCustomIcon: isCustomIcon,
                customIconUrl: customIconUrl
            };
        });
    }

    get previewActiveModule() {
        return this.modules.find(mod => mod.API_Name__c === this.previewActiveTab) || {};
    }

    get previewActiveCategories() {
        if (!this.previewActiveModule.Id) return [];
        // Only active categories in the preview mode
        return this.categories.filter(cat => cat.Module__c === this.previewActiveModule.Id && cat.Active__c);
    }

    get previewActiveArticles() {
        if (!this.previewActiveModule.Id) return [];
        // Only published articles in the preview mode
        return this.articles.filter(art => art.Module__c === this.previewActiveModule.Id && art.Published__c);
    }

    get previewUpdates() {
        const today = new Date().toISOString().split('T')[0];
        // Active updates only, and not expired
        return this.updates.filter(upd => upd.Active__c && (!upd.Expiry_Date__c || upd.Expiry_Date__c >= today));
    }

    // Portal Preview Tab checkers
    get isPreviewFeatureDescriptionsTab() { return this.previewActiveModule.Layout_Type__c === 'feature-descriptions'; }
    get isPreviewVideosTab() { return this.previewActiveModule.Layout_Type__c === 'videos'; }
    get isPreviewFAQsTab() { return this.previewActiveModule.Layout_Type__c === 'faqs'; }
    get isPreviewDownloadsTab() { return this.previewActiveModule.Layout_Type__c === 'downloads'; }
    get isPreviewPoliciesTab() { return this.previewActiveModule.Layout_Type__c === 'policies'; }
    get isPreviewUserManualTab() { return this.previewActiveModule.Layout_Type__c === 'user-manual'; }
    get isPreviewCustomTab() { 
        return !['feature-descriptions', 'videos', 'faqs', 'downloads', 'policies', 'user-manual'].includes(this.previewActiveModule.Layout_Type__c);
    }

    handlePreviewTabSelect(event) {
        this.previewActiveTab = event.currentTarget.dataset.id;
    }

    // Preview Switch
    togglePreviewMode() {
        this.isPreviewMode = !this.isPreviewMode;
        if (this.isPreviewMode) {
            // Set default active tab on enter preview
            const activeModules = this.modules.filter(mod => mod.Active__c);
            if (activeModules.length > 0) {
                this.previewActiveTab = activeModules[0].API_Name__c;
            }
        }
    }

    get previewButtonLabel() {
        return this.isPreviewMode ? 'Exit Portal Preview' : 'Preview Portal View';
    }

    get previewButtonClass() {
        return this.isPreviewMode ? 'preview-mode-btn preview-active' : 'preview-mode-btn';
    }

    get previewIcon() {
        return this.isPreviewMode ? 'utility:close' : 'utility:preview';
    }

    // Global Search Handlers
    handleGlobalSearch(event) {
        this.globalSearchQuery = event.target.value;
    }

    get isShowingSearchResults() {
        return !!this.globalSearchQuery;
    }

    get searchResultsArticles() {
        if (!this.globalSearchQuery) return [];
        const query = this.globalSearchQuery.toLowerCase();
        return this.articles.filter(art => {
            return (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                   (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                   (art.Tags__c && art.Tags__c.toLowerCase().includes(query)) ||
                   (art.Content__c && art.Content__c.toLowerCase().includes(query));
        });
    }

    get searchModuleLayoutType() {
        const modId = this.selectedModuleIdForSearch;
        if (modId) {
            const searchId = modId.substring(0, 15);
            const mod = this.modules.find(m => m.Id && m.Id.substring(0, 15) === searchId);
            return mod ? mod.Layout_Type__c : 'feature-descriptions';
        }
        return 'feature-descriptions';
    }

    get selectedModuleIdForSearch() {
        // Return active modules context if there's any, or first module context
        if (this.selectedSidebar !== 'modules' && this.selectedSidebar !== 'updates') {
            return this.selectedSidebar;
        }
        return this.modules.length > 0 ? this.modules[0].Id : null;
    }

    clearGlobalSearch() {
        this.globalSearchQuery = '';
    }
}
