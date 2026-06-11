import { LightningElement, track, wire } from 'lwc';
import getKnowledgeData from '@salesforce/apex/KnowledgeController.getKnowledgeData';
import { CurrentPageReference } from 'lightning/navigation';

// Static resources for custom module icons
import kbFeatureIcon from '@salesforce/resourceUrl/kb_feature_icon';
import kbVideoIcon from '@salesforce/resourceUrl/kb_video_icon';
import kbFaqIcon from '@salesforce/resourceUrl/kb_faq_icon';
import kbDownloadIcon from '@salesforce/resourceUrl/kb_download_icon';
import kbPolicyIcon from '@salesforce/resourceUrl/kb_policy_icon';
import kbManualIcon from '@salesforce/resourceUrl/kb_manual_icon';

export default class KnowledgeManagement extends LightningElement {
    @track activeTab = ''; // Set dynamically to first module API Name

    @wire(CurrentPageReference)
    handlePageReference(pageRef) {
        if (pageRef && pageRef.state && pageRef.state.c__tab) {
            this.activeTab = pageRef.state.c__tab;
        }
    }
    @track allModules = [];
    @track allCategories = [];
    @track allArticles = [];
    @track allUpdates = [];
    @track isLoading = true;

    @wire(getKnowledgeData)
    wiredKnowledge({ error, data }) {
        this.isLoading = true;
        if (data) {
            this.allModules = data.modules;
            this.allCategories = data.categories;
            this.allArticles = data.articles;
            this.allUpdates = data.updates;

            // Set default active tab to the first module
            if (this.allModules && this.allModules.length > 0 && !this.activeTab) {
                this.activeTab = this.allModules[0].API_Name__c;
            }
            this.isLoading = false;
        } else if (error) {
            console.error('Error loading Knowledge data:', error);
            this.isLoading = false;
        }
    }

    // Dynamic modules with class computations
    get modulesList() {
        return this.allModules.map(mod => {
            const isActive = this.activeTab === mod.API_Name__c;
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

    // Category checkers to control UI visibility based on the active tab
    get isFeatureDescriptionsTab() { return this.activeModule.Layout_Type__c === 'feature-descriptions'; }
    get isVideosTab() { return this.previewActiveModule ? this.activeModule.Layout_Type__c === 'videos' : this.activeModule.Layout_Type__c === 'videos'; } // unified fallback
    get isFAQsTab() { return this.activeModule.Layout_Type__c === 'faqs'; }
    get isDownloadsTab() { return this.activeModule.Layout_Type__c === 'downloads'; }
    get isPoliciesTab() { return this.activeModule.Layout_Type__c === 'policies'; }
    get isUserManualTab() { return this.activeModule.Layout_Type__c === 'user-manual'; }
    get isCustomTab() { 
        // Fallback for any admin-created custom tab that doesn't match standard layout
        return !['feature-descriptions', 'videos', 'faqs', 'downloads', 'policies', 'user-manual'].includes(this.activeModule.Layout_Type__c);
    }

    // Get current active module info
    get activeModule() {
        return this.allModules.find(mod => mod.API_Name__c === this.activeTab) || {};
    }

    // Dynamic subsets of categories and articles for the active tab/module
    get activeCategories() {
        if (!this.activeModule.Id) return [];
        return this.allCategories.filter(cat => cat.Module__c === this.activeModule.Id);
    }

    get activeArticles() {
        if (!this.activeModule.Id) return [];
        return this.allArticles.filter(art => art.Module__c === this.activeModule.Id);
    }

    // Event Handlers
    handleTabSelect(event) {
        this.activeTab = event.currentTarget.dataset.id;
    }
}
